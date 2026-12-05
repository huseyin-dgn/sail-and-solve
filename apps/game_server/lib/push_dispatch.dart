import 'dart:convert';

import 'package:http/http.dart' as http;

import 'bounded_io.dart';
import 'push_token_cipher.dart';
import 'supabase_gateway.dart';

enum PushOutcome { accepted, unregistered, rejected, skipped }

/// No user-specific content, URLs, owner IDs, invite codes or financial data.
/// The operator obtains a short-lived OAuth token using approved Google IAM.
final class FcmSender {
  FcmSender(this.client, {required this.project, required this.accessToken}) {
    if (!RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$').hasMatch(project) ||
        accessToken.isEmpty ||
        accessToken.length > 4096 ||
        !RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(accessToken)) {
      throw ArgumentError('Invalid FCM configuration');
    }
  }
  final http.Client client;
  final String project, accessToken;

  Future<PushOutcome> send(
    String token,
    String language, {
    DateTime? now,
  }) async {
    if (!validPushToken(token) || !const {'tr', 'en'}.contains(language)) {
      return PushOutcome.rejected;
    }
    try {
      final expires = (now ?? DateTime.now()).toUtc().add(
        const Duration(minutes: 5),
      );
      final response = await boundedHttp(
        client,
        'POST',
        Uri.https('fcm.googleapis.com', '/v1/projects/$project/messages:send'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        limit: 65536,
        body: {
          'message': {
            'token': token,
            'notification': {
              'title': 'Sail & Solve',
              'body': language == 'tr'
                  ? 'Yeni etkinlikleri kontrol etmek için oyunu aç.'
                  : 'Open the game to check for new activity.',
            },
            'android': {
              'ttl': '300s',
              'priority': 'normal',
              'notification': {
                'tag': 'sail_activity',
                'channel_id': 'sail_activity',
              },
            },
            'apns': {
              'headers': {
                'apns-expiration': '${expires.millisecondsSinceEpoch ~/ 1000}',
                'apns-collapse-id': 'sail_activity',
                'apns-priority': '10',
              },
            },
          },
        },
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        return decoded is Map && decoded['name'] is String
            ? PushOutcome.accepted
            : PushOutcome.rejected;
      }
      if (response.statusCode == 404) {
        final decoded = jsonDecode(response.body);
        final error = decoded is Map ? decoded['error'] : null;
        final details = error is Map ? error['details'] : null;
        if (details is List &&
            details.any(
              (d) =>
                  d is Map &&
                  d['@type'] ==
                      'type.googleapis.com/google.firebase.fcm.v1.FcmError' &&
                  d['errorCode'] == 'UNREGISTERED',
            ))
          return PushOutcome.unregistered;
      }
    } catch (_) {
      // Uncertain send is deliberately not retried; never log raw responses.
    }
    return PushOutcome.rejected;
  }
}

final class PushDispatcher {
  const PushDispatcher(this.gateway, this.cipher, this.sender);
  final SupabaseGateway gateway;
  final PushTokenCipher cipher;
  final FcmSender sender;

  Future<Map<String, int>> run({int limit = 10}) async {
    if (limit < 1 || limit > 10) throw ArgumentError('Invalid batch limit');
    final counts = <String, int>{for (final o in PushOutcome.values) o.name: 0};
    for (var i = 0; i < limit; i++) {
      final raw = await gateway.rpc('service_push_claim', {});
      if (raw == null) break;
      if (raw is! Map) throw StateError('Invalid push claim');
      PushOutcome outcome;
      try {
        final token = cipher.open(
          raw['owner'] as String,
          raw['session'] as String,
          raw['hash'] as String,
          Map<String, Object?>.from(raw['sealed'] as Map),
        );
        final identity = {
          'p_session': raw['session'],
          'p_attempt': raw['attempt'],
          'p_hash': raw['hash'],
        };
        if (await gateway.rpc('service_push_check', {
              ...identity,
              'p_edge': raw['edge'],
            }) !=
            true) {
          outcome = PushOutcome.skipped;
        } else {
          outcome = await sender.send(token, raw['language'] as String);
          if (outcome == PushOutcome.unregistered) {
            await gateway.rpc('service_push_forget', identity);
          }
        }
      } catch (_) {
        outcome = PushOutcome.rejected;
      }
      counts[outcome.name] = counts[outcome.name]! + 1;
    }
    return counts;
  }
}
