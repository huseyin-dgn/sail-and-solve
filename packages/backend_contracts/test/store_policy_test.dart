import 'package:backend_contracts/store_policy.dart';
import 'package:test/test.dart';

void main() {
  test('one currency, stable development catalog, unsupported/provider products unavailable', () {
    expect(StorePolicy.currency, 'harbor-credit');
    expect(StorePolicy.catalog()['development'], true);
    final ids = <Object?>{};
    for (final p in StorePolicy.products) {
      StorePolicy.validate(p);
      expect(ids.add(p['id']), true);
      if (p['kind'] == 'ad' || p['kind'] == 'iap' || p['kind'] == 'help')
        expect(p['enabled'], false);
    }
    for (final price in [-1, 1000000000001, 2.5]) {
      expect(
        () => StorePolicy.validate({
          ...StorePolicy.products.first,
          'price': price,
        }),
        throwsFormatException,
      );
    }
  });
  test(
    'readiness is fail closed and ranked can never use money or rewarded ads',
    () {
      const all = MonetizationReadiness(
        native: true,
        providerVerified: true,
        accountBinding: true,
        capacity: true,
        consent: true,
        productionConfig: true,
      );
      expect(all.allowed(release: true, ranked: true), false);
      expect(const MonetizationReadiness().live, false);
    },
  );
}
