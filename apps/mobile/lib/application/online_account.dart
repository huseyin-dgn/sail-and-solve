enum AccountPhase {
  unavailable,
  localGuest,
  loading,
  authenticated,
  cachedOffline,
  expired,
  signedOut,
  linking,
  confirmation,
  recovery,
  failure,
}

final class AccountIdentity {
  const AccountIdentity(
    this.id, {
    required this.anonymous,
    required this.confirmed,
  });
  final String id;
  final bool anonymous, confirmed;
  bool get rankedEligible => !anonymous && confirmed;
}

/// Provider extension boundary; disabled OAuth providers are never presented as
/// working login buttons. UUID always comes from the authenticated provider.
final class OAuthCapability {
  const OAuthCapability(this.provider, {this.configured = false});
  final String provider;
  final bool configured;
  static const providers = [
    OAuthCapability('google'),
    OAuthCapability('apple'),
  ];
}
