import 'package:backend_contracts/backend_contracts.dart';
import 'package:test/test.dart';

void main() {
  test('canonical checksum independent of map insertion order', () {
    expect(
      contentChecksum(canonicalJson({'b': 2, 'a': 1})),
      contentChecksum(canonicalJson({'a': 1, 'b': 2})),
    );
  });
  test('cryptographic operation IDs are unique valid portable UUIDs', () {
    final values = List.generate(100, (_) => operationUuid());
    expect(values.toSet().length, 100);
    expect(values.every(validUuid), isTrue);
  });
  test('invalid owner, size and schema cannot create an envelope', () {
    expect(
      () => CloudEnvelope(
        owner: 'email@example.test',
        payload: '{}',
        revision: 1,
        checksum: contentChecksum('{}'),
        serverTime: DateTime.utc(2026),
      ),
      throwsArgumentError,
    );
    const owner = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';
    final large = 'x' * (cloudMaximumBytes + 1);
    expect(
      () => CloudEnvelope(
        owner: owner,
        payload: large,
        revision: 1,
        checksum: contentChecksum(large),
        serverTime: DateTime.utc(2026),
      ),
      throwsArgumentError,
    );
  });
}
