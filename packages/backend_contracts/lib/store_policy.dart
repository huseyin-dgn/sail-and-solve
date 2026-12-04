/// Development presentation contract; no production prices or second currency.
abstract final class StorePolicy {
  static const id = 'store-development',
      version = 1,
      currency = 'harbor-credit';
  static const products = <Map<String, Object?>>[
    {
      'id': 'paid-hint',
      'policy': version,
      'kind': 'hint',
      'domain': 'personal',
      'account': 'local',
      'platforms': ['android', 'ios', 'web'],
      'price': 5,
      'benefit': 1,
      'enabled': true,
      'mode': 'personal-endless',
      'titleKey': 'storeHint',
      'limit': 3,
    },
    {
      'id': 'verified-hint',
      'policy': version,
      'kind': 'hint',
      'domain': 'server-development',
      'account': 'verified-permanent',
      'platforms': ['android', 'ios', 'web'],
      'price': 5,
      'benefit': 1,
      'enabled': true,
      'mode': 'personal-endless',
      'titleKey': 'storeHint',
      'limit': 3,
    },
    {
      'id': 'dev-credit-pack',
      'policy': version,
      'kind': 'iap',
      'domain': 'server-development',
      'account': 'verified-permanent',
      'platforms': ['android', 'ios'],
      'price': null,
      'benefit': 25,
      'enabled': false,
      'sku': 'dev.harbor.credit25',
      'titleKey': 'storeCreditPack',
      'limit': 1,
    },
    {
      'id': 'dev-rewarded-credit',
      'policy': version,
      'kind': 'ad',
      'domain': 'server-development',
      'account': 'verified-permanent',
      'platforms': ['android', 'ios'],
      'price': null,
      'benefit': 5,
      'enabled': false,
      'placement': 'development-rewarded',
      'titleKey': 'storeRewarded',
      'limit': 3,
    },
    {
      'id': 'unsupported-helpers',
      'policy': version,
      'kind': 'help',
      'domain': 'personal',
      'account': 'local',
      'platforms': ['android', 'ios', 'web'],
      'price': null,
      'benefit': 1,
      'enabled': false,
      'titleKey': 'storeOtherHelp',
      'limit': 0,
    },
  ];
  static Map<String, Object?> catalog() => {
    'policy': id,
    'version': version,
    'currency': currency,
    'development': true,
    'products': products,
    'nativePayments': false,
    'rewardedAds': false,
  };
  static bool get serverHintEnabled =>
      products.any((p) => p['id'] == 'verified-hint' && p['enabled'] == true);
  static void validate(Map<String, Object?> p) {
    if (p['policy'] != version ||
        p['id'] is! String ||
        (p['id'] as String).isEmpty ||
        (p['id'] as String).length > 128 ||
        !{'hint', 'iap', 'ad', 'help'}.contains(p['kind']) ||
        !{'personal', 'server-development'}.contains(p['domain']) ||
        !{'local', 'verified-permanent'}.contains(p['account']) ||
        p['enabled'] is! bool ||
        p['limit'] is! int ||
        (p['limit'] as int) < 0 ||
        (p['limit'] as int) > 64 ||
        p['platforms'] is! List ||
        (p['platforms'] as List).isEmpty ||
        (p['platforms'] as List).any(
          (v) => !{'android', 'ios', 'web'}.contains(v),
        ) ||
        (p['kind'] == 'hint' &&
            (p['mode'] != 'personal-endless' || p['price'] is! int)) ||
        p['benefit'] is! int ||
        (p['benefit'] as int) <= 0 ||
        (p['benefit'] as int) > 1000000 ||
        (p['price'] != null &&
            (p['price'] is! int ||
                (p['price'] as int) < 0 ||
                (p['price'] as int) > 1000000000000)))
      throw const FormatException('invalid_catalog');
  }
}

enum CommercePhase {
  unavailable,
  intent,
  pending,
  verified,
  committed,
  applied,
  finalized,
  canceled,
  rejected,
  retry,
  reversed,
  review,
}

/// No flag alone can activate live transactions. Provider trust, account binding,
/// fulfillment, consent and published platform configuration must all be ready.
final class MonetizationReadiness {
  const MonetizationReadiness({
    this.native = false,
    this.providerVerified = false,
    this.accountBinding = false,
    this.capacity = false,
    this.consent = false,
    this.productionConfig = false,
    this.fixture = false,
  });
  final bool native,
      providerVerified,
      accountBinding,
      capacity,
      consent,
      productionConfig,
      fixture;
  bool get live =>
      native &&
      providerVerified &&
      accountBinding &&
      capacity &&
      consent &&
      productionConfig &&
      !fixture;
  bool allowed({required bool release, required bool ranked}) =>
      !ranked && !fixture && live;
}
