import 'package:backend_contracts/backend_contracts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../application/cloud_sync.dart';

final class SupabaseCloud implements CloudProvider {
  const SupabaseCloud(this.client);
  final SupabaseClient client;
  Future<Object?> _rpc(String name, [Map<String, Object?>? params]) async {
    try {
      final result = await client
          .rpc(name, params: params)
          .timeout(const Duration(seconds: 12));
      if (result is Map && result['error'] != null) {
        throw SyncFailure(switch (result['error']) {
          'revision_conflict' => SyncPhase.conflict,
          'operation_limit' => SyncPhase.quota,
          'rate_limited' => SyncPhase.rateLimited,
          'invalid_payload' => SyncPhase.corrupt,
          _ => SyncPhase.failure,
        });
      }
      return result;
    } on SyncFailure {
      rethrow;
    } on PostgrestException catch (e) {
      final phase = ['500', '502', '503', '504'].contains(e.code)
          ? SyncPhase.serverUnavailable
          : e.code == '429'
          ? SyncPhase.rateLimited
          : e.message.contains('revision_conflict')
          ? SyncPhase.conflict
          : e.message.contains('operation_limit')
          ? SyncPhase.quota
          : e.message.contains('rate_limited')
          ? SyncPhase.rateLimited
          : e.code == 'PGRST301'
          ? SyncPhase.expired
          : SyncPhase.failure;
      throw SyncFailure(phase);
    } on AuthException {
      throw const SyncFailure(SyncPhase.expired);
    } catch (_) {
      throw const SyncFailure(SyncPhase.offline);
    }
  }

  @override
  Future<CloudEnvelope?> fetch() async {
    final value = await _rpc('cloud_get');
    if (value == null) return null;
    try {
      return CloudEnvelope.fromJson(value as Map);
    } catch (_) {
      throw const SyncFailure(SyncPhase.corrupt);
    }
  }

  @override
  Future<Map<String, Object?>> upload({
    required int parent,
    required String operation,
    required String payload,
    required String checksum,
  }) async => Map<String, Object?>.from(
    await _rpc('cloud_put', {
      'p_parent': parent,
      'p_operation': operation,
      'p_payload': payload,
      'p_checksum': checksum,
    }) as Map,
  );
}
