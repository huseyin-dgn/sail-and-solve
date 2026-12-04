import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/ranked_policy.dart';

import 'supabase_gateway.dart';

void _replayWorker(List<Object?> message) {
  final port = message[0] as SendPort;
  try {
    port.send(
      RankedPolicy.replay(
        message[1] as String,
        message[2] as int,
        Map<String, Object?>.from(message[3] as Map),
      ).toJson(),
    );
  } on FormatException catch (e) {
    port.send({'verified': false, 'reason': e.message});
  } catch (_) {
    port.send({'verified': false, 'reason': 'invalid_replay'});
  }
}

Future<Map<String, Object?>> isolatedReplay(
  String run,
  int seed,
  Map<String, Object?> body,
) async {
  final receive = ReceivePort();
  Isolate? isolate;
  try {
    isolate = await Isolate.spawn(_replayWorker, [
      receive.sendPort,
      run,
      seed,
      body,
    ]);
    return Map<String, Object?>.from(
      await receive.first.timeout(const Duration(seconds: 2)) as Map,
    );
  } on TimeoutException {
    return {'verified': false, 'reason': 'replay_budget'};
  } finally {
    isolate?.kill(priority: Isolate.immediate);
    receive.close();
  }
}

final class RankedApi {
  const RankedApi(this.gateway);
  final SupabaseGateway gateway;
  Future<Object?> handle(
    String method,
    String path,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    final uri = Uri.parse(path);
    if (method == 'POST' && uri.path == '/v1/runs/start') {
      if (body.length != 1 || body['protocol'] != 1)
        throw const ApiFailure(400, 'protocol_required');
      final random = Random.secure(),
          seed = random.nextInt(1 << 26) * (1 << 26) + random.nextInt(1 << 26),
          run = operationUuid();
      final initial = RankedPolicy.issued(
        run,
        seed,
        DateTime.now(),
        DateTime.now(),
      );
      final issued = await gateway.rpc('service_rank_issue', {
        'p_owner': user.id,
        'p_run': run,
        'p_seed': seed,
        'p_initial': initial['initialFingerprint'],
      }) as Map;
      return {
        ...initial,
        'issuedAt': issued['issuedAt'],
        'expiresAt': issued['expiresAt'],
      };
    }
    if (method == 'POST' && uri.path == '/v1/runs/submit') {
      final run = body['run'], operation = body['operation'];
      if (run is! String ||
          !validUuid(run) ||
          operation is! String ||
          !validUuid(operation)) {
        throw const ApiFailure(400, 'invalid_submission');
      }
      final lease = operationUuid(),
          digest = contentChecksum(canonicalJson(body));
      final claim = await gateway.rpc('service_rank_claim', {
        'p_owner': user.id,
        'p_run': run,
        'p_operation': operation,
        'p_digest': digest,
        'p_lease': lease,
      }) as Map;
      if (claim['receipt'] != null) return claim['receipt'];
      if (claim['pending'] == true) return {'verified': false, 'pending': true};
      final result =
          claim['policy'] != RankedPolicy.id ||
              claim['initialFingerprint'] != body['initialFingerprint']
          ? <String, Object?>{'verified': false, 'reason': 'policy_mismatch'}
          : await isolatedReplay(run, claim['seed'] as int, body);
      if (await gateway.rpc('service_session_active', {
            'p_owner': user.id,
            'p_session': user.session,
          }) !=
          true) {
        throw const ApiFailure(401, 'revoked_session');
      }
      return gateway.rpc('service_rank_finish', {
        'p_owner': user.id,
        'p_run': run,
        'p_lease': lease,
        'p_receipt': result,
      });
    }
    if (method == 'GET' && uri.path.startsWith('/v1/runs/')) {
      final run = uri.path.substring('/v1/runs/'.length);
      if (!validUuid(run)) throw const ApiFailure(400, 'invalid_run');
      final status = await gateway.rpc('service_rank_status', {
        'p_owner': user.id,
        'p_run': run,
      });
      if (status == null) throw const ApiFailure(404, 'run_unavailable');
      return status;
    }
    if (method == 'GET' && uri.path == '/v1/leaderboard') {
      final limit = int.tryParse(uri.queryParameters['limit'] ?? '20'),
          offset = int.tryParse(uri.queryParameters['offset'] ?? '0');
      if (limit == null ||
          offset == null ||
          limit < 1 ||
          limit > 50 ||
          offset < 0 ||
          offset > 1000)
        throw const ApiFailure(400, 'page_limit');
      return gateway.rpc('service_leaderboard', {
        'p_owner': user.id,
        'p_limit': limit,
        'p_offset': offset,
      });
    }
    throw const ApiFailure(404, 'not_found');
  }
}
