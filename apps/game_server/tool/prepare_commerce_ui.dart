import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';

import '../test/local_fixture.dart';

/// Isolated development ledger seed; not a Google verification or HTTP grant.
Future<void> main() async {
  final f = LocalFixture(),
      user = jsonDecode(
        File('../../.local/ui-user.json').readAsStringSync(),
      ) as Map;
  final intent = await f.adminRpc('service_econ_intent', {
    'p_owner': user['id'],
    'p_operation': operationUuid(),
    'p_product': 'dev-credit-pack',
    'p_policy': 1,
    'p_provider': true,
  }) as Map;
  await f.adminRpc('service_econ_provider_grant', {
    'p_owner': user['id'],
    'p_intent': intent['intent'],
    'p_nonce': intent['nonce'],
    'p_provider': 'play-test',
    'p_identity': contentChecksum('explicit-ui-fixture/${operationUuid()}'),
  });
  f.client.close();
  stdout.writeln(
    'Isolated local development fixture: 25 server credits. Not a provider purchase; no client grant route.',
  );
}
