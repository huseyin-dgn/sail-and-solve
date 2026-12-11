// ignore_for_file: deprecated_member_use
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/endless_controller.dart';
import '../../application/purchase_flow.dart';
import '../../application/rewarded_flow.dart';
import '../../application/store_controller.dart';
import '../../infrastructure/game_api_client.dart';
import '../../infrastructure/native_monetization.dart';
import '../../infrastructure/supabase_account.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/store_final_art.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    this.account,
    this.endless,
    this.monetizationReadiness = const MonetizationReadiness(),
    this.rewardedUnit = '',
  });
  final SupabaseAccount? account;
  final EndlessController? endless;
  final MonetizationReadiness monetizationReadiness;
  final String rewardedUnit;
  @override
  State<StoreScreen> createState() => _StoreState();
}

class _StoreState extends State<StoreScreen> {
  StoreController? _online;
  GameApiClient? _client;
  PurchaseFlow? _purchases;
  RewardedFlow? _rewarded;
  NativeRewardedAdapter? _rewardAdapter;
  bool _initialized = false, _busy = false;
  String? _notice;
  String? _hintText;
  void _showHint(EndlessController c) {
    final hint = c.harbor.state.runtime.hint, l = context.l10n;
    final cargo = hint?.cargoId == null
        ? null
        : c.harbor.state.transfer.locate(hint!.cargoId!)?.cargo;
    if (cargo == null) {
      _hintText = l.storeHintPrepared;
      return;
    }
    final points = c.harbor.state.transfer.fleet.loadingPoints;
    final index = points.indexWhere(
      (p) => p.ship?.id == hint?.destination?.ownerId,
    );
    final target = index >= 0
        ? String.fromCharCode(65 + index)
        : PrototypeL10n(context).t('storage');
    _hintText = l.storeHintSuggestion(
      '${PrototypeL10n(context).color(cargo.properties.colorId)} ${cargo.capacityUnits}',
      target,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      widget.account?.addListener(_accountChanged);
      _connect();
    }
  }

  void _accountChanged() {
    if (mounted) {
      _connect();
      setState(() {});
    }
  }

  void _connect() {
    _purchases?.dispose();
    _rewarded?.dispose();
    _purchases = null;
    _rewarded = null;
    _rewardAdapter = null;
    _online?.dispose();
    _client?.close();
    _online = null;
    _client = null;
    final account = widget.account,
        app = AppScope.of(context),
        id = widget.account?.identity;
    if (account == null || !account.online || id?.rankedEligible != true)
      return;
    final generation = account.sessionEpoch,
        local = app.journeyOwnerKey,
        epoch = app.ownerEpoch;
    final client = GameApiClient(account);
    _client = client;
    if (!client.configured) return;
    final controller = StoreController(
      app: app,
      transport: client,
      owner: id!.id,
      authorized: () =>
          mounted &&
          account.online &&
          account.identity?.id == id.id &&
          generation == account.sessionEpoch &&
          local == app.journeyOwnerKey &&
          epoch == app.ownerEpoch,
    );
    _online = controller;
    controller.refresh().catchError((Object _) {});
    _connectProviders(
      client,
      app,
      id.id,
      () =>
          identical(client, _client) &&
          mounted &&
          account.online &&
          account.identity?.id == id.id &&
          generation == account.sessionEpoch &&
          local == app.journeyOwnerKey &&
          epoch == app.ownerEpoch,
    ).catchError((Object _) {});
  }

  void _providerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _connectProviders(
    GameApiClient client,
    AppSession app,
    String owner,
    bool Function() valid,
  ) async {
    final caps = await client.request('GET', '/v1/monetization/capabilities');
    if (!valid() ||
        caps['fixture'] != false ||
        !nativeCommercePlatform ||
        defaultTargetPlatform != TargetPlatform.android ||
        !widget.monetizationReadiness.live)
      return;
    if (caps['play'] == true) {
      final flow = PurchaseFlow(
        app: app,
        owner: owner,
        transport: client,
        platform: NativePurchaseAdapter(
          readiness: widget.monetizationReadiness,
        ),
        authorized: valid,
      );
      _purchases = flow;
      flow.addListener(_providerChanged);
      await flow.connect();
    }
    if (!valid()) return;
    if (caps['rewarded'] == true && widget.rewardedUnit.isNotEmpty) {
      final adapter = NativeRewardedAdapter(
        readiness: widget.monetizationReadiness,
      );
      _rewardAdapter = adapter;
      _rewarded = RewardedFlow(
        app: app,
        owner: owner,
        transport: client,
        presentation: NativeRewardedPresentation(
          adapter: adapter,
          unit: widget.rewardedUnit,
          ownerValid: valid,
        ),
        authorized: valid,
        // Store is opened from an already paused personal run; do not resume
        // gameplay behind the route or change a ranked session.
        pause: () {},
        resume: () {},
      );
      _rewarded!.addListener(_providerChanged);
    }
    _providerChanged();
  }

  Future<void> _reward() async {
    final flow = _rewarded, adapter = _rewardAdapter;
    if (flow == null ||
        adapter == null ||
        !await _confirm(context.l10n.storeRewarded) ||
        !mounted ||
        !identical(flow, _rewarded))
      return;
    await _action(() async {
      final consent = await adapter.consent(userChosen: true);
      if (!mounted || !identical(flow, _rewarded)) return;
      await flow.show(optedIn: true, consentReady: consent, ranked: false);
      if (flow.phase != CommercePhase.committed) {
        throw const OnlineFailure('provider_pending');
      }
      await _online?.refresh();
    });
  }

  Future<void> _buyPack() async {
    final flow = _purchases;
    if (flow == null ||
        !await _confirm(context.l10n.storeConfirm) ||
        !mounted ||
        !identical(flow, _purchases))
      return;
    await _action(() async {
      await flow.buy(ranked: false);
      // A launched payment sheet is pending, never a completed purchase.
      if (flow.phase != CommercePhase.finalized) {
        throw const OnlineFailure('provider_pending');
      }
    });
  }

  Future<void> _refreshProviders() async {
    await _action(() async {
      await _purchases?.recover();
      await _rewarded?.refresh();
      await _online?.refresh();
      if (_purchases?.pending != null || _rewarded?.pending != null) {
        throw const OnlineFailure('provider_pending');
      }
    });
  }

  Future<bool> _confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(MaterialLocalizations.of(c).okButtonLabel),
            ),
          ],
        ),
      ) ==
      true;
  Future<void> _action(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await operation();
      if (mounted) setState(() => _notice = context.l10n.storeCommitted);
    } catch (e) {
      if (mounted)
        setState(
          () => _notice = e is OnlineFailure && e.code == 'insufficient_funds'
              ? context.l10n.storeInsufficient
              : context.l10n.storePending,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _personal() async {
    final c = widget.endless;
    if (c == null) {
      await Navigator.pushNamed(context, '/endless-run');
      return;
    }
    if (!await _confirm(context.l10n.storeConfirm) || !mounted) return;
    await _action(() async {
      final paused = c.harbor.state.status == GameSessionStatus.paused;
      if (paused) c.harbor.resume();
      try {
        await c.purchase('paid-hint');
        if (mounted) _showHint(c);
      } finally {
        if (paused) c.harbor.pause();
      }
    });
  }

  Future<void> _purchase() async {
    final controller = _online;
    if (controller == null ||
        !await _confirm(context.l10n.storeConfirm) ||
        !mounted ||
        !identical(controller, _online))
      return;
    await _action(controller.purchase);
  }

  Future<void> _consume(String entitlement) async {
    final c = widget.endless, account = widget.account, client = _client;
    final id = account?.identity?.id, generation = account?.sessionEpoch;
    if (c == null ||
        account == null ||
        client == null ||
        !await _confirm(context.l10n.storeConfirm) ||
        !mounted ||
        id == null ||
        account.identity?.id != id ||
        account.sessionEpoch != generation)
      return;
    await _action(() async {
      final paused = c.harbor.state.status == GameSessionStatus.paused;
      if (paused) c.harbor.resume();
      try {
        await c.purchaseVerified(
          authOwner: id,
          entitlement: entitlement,
          authorized: () =>
              account.online &&
              account.identity?.id == id &&
              account.sessionEpoch == generation,
          consume: (b) => client.request('POST', '/v1/store/consume', body: b),
        );
        if (mounted) _showHint(c);
      } finally {
        if (paused) c.harbor.pause();
      }
      await _online!.refresh();
    });
  }

  Future<void> _recover() async {
    final account = widget.account, client = _client;
    final id = account?.identity?.id, generation = account?.sessionEpoch;
    if (widget.endless != null ||
        account == null ||
        client == null ||
        !await _confirm(context.l10n.storeRecoveryNotice) ||
        !mounted ||
        id == null ||
        account.identity?.id != id ||
        account.sessionEpoch != generation)
      return;
    final app = AppScope.of(context);
    await _action(
      () => app.recoverVerifiedHint(
        authOwner: id,
        confirmed: true,
        authorized: () =>
            account.online &&
            account.identity?.id == id &&
            account.sessionEpoch == generation,
        consume: (b) => client.request('POST', '/v1/store/consume', body: b),
      ),
    );
  }

  @override
  void dispose() {
    _purchases?.dispose();
    _rewarded?.dispose();
    widget.account?.removeListener(_accountChanged);
    _online?.dispose();
    _client?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final online = _online;
    return online == null
        ? _body()
        : AnimatedBuilder(animation: online, builder: (_, _) => _body());
  }

  Widget _body() {
    final l = context.l10n,
        app = AppScope.of(context),
        online = _online,
        wallet = online?.wallet;
    final active = _busy || online?.busy == true;
    final entitlements = wallet?['entitlements'] as List? ?? const [],
        history = wallet?['history'] as List? ?? const [];
    final service = app.progressionPolicy.services['paid-hint'];
    final products = online?.catalog?['products'] as List? ?? const [];
    final serverHint =
        products
                .where((p) => p is Map && p['id'] == 'verified-hint')
                .firstOrNull
            as Map?;
    final canNative = _purchases?.available == true || _rewarded != null;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final balance = app.playerProgression.wallet.balance;
    final unavailable = tr ? 'Kullanılamıyor' : 'Unavailable';
    final packAvailable =
        _purchases?.available == true && _purchases!.products.isNotEmpty;
    final hintEnabled = service?.enabled == true;
    final serverEnabled =
        online != null &&
        (online.pending != null ||
            (wallet != null &&
                serverHint?['enabled'] == true &&
                app.remoteConfig.allows('store')));
    return FinalStorePage(
      tr: tr,
      balance: balance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FinalStoreWallet(
            key: const ValueKey('art24-wallet'),
            tr: tr,
            balance: balance,
            serverBalance: wallet?['balance'],
            trustNote: l.storeTrust,
          ),
          const SizedBox(height: 11),
          FinalStoreSection(
            key: const ValueKey('art24-helpers'),
            title: tr ? 'Yardımcılar' : 'Helpers',
            icon: Icons.lightbulb_rounded,
            children: [
              FinalStoreProducts(
                first: FinalStoreProduct(
                  asset: 'hint',
                  title: tr ? 'İpucu' : 'Hint',
                  description: hintEnabled
                      ? (tr
                            ? 'Doğru hamleyi bul. Sefer başına en fazla ${service!.purchaseLimit}.'
                            : 'Find a legal move. Up to ${service!.purchaseLimit} per run.')
                      : unavailable,
                  actionKey: const ValueKey('store-personal-hint'),
                  actionLabel: !hintEnabled
                      ? unavailable
                      : widget.endless == null
                      ? (tr ? 'Endless aç' : 'Open Endless')
                      : (tr
                            ? '${service!.price} kredi'
                            : '${service!.price} credits'),
                  onPressed: active || !hintEnabled ? null : _personal,
                ),
                second: FinalStoreProduct(
                  asset: 'hint',
                  title: tr ? 'Sunucu ipucu' : 'Server hint',
                  description: tr
                      ? 'Bağlı hesabın ipucu hakkı.'
                      : 'Hint entitlement for the linked account.',
                  actionKey: const ValueKey('store-server-purchase'),
                  actionLabel: online?.pending != null
                      ? l.storeRetry
                      : serverEnabled && serverHint?['price'] is int
                      ? (tr
                            ? "${serverHint!['price']} kredi"
                            : "${serverHint!['price']} credits")
                      : unavailable,
                  onPressed: active || !serverEnabled ? null : _purchase,
                ),
              ),
              if (!app.remoteConfig.allows('store'))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr
                        ? 'Yeni çevrimiçi işlemler duraklatıldı.'
                        : 'New online transactions are paused.',
                  ),
                ),
              if (online == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr
                        ? 'Çevrimdışı oyun kullanılabilir.'
                        : 'Offline play is available.',
                  ),
                ),
              if (_notice != null) Text(_notice!),
              if (_hintText != null)
                Text(_hintText!, key: const ValueKey('store-hint-result')),
              if (online?.error != null)
                Text(
                  online!.error == 'insufficient_funds'
                      ? l.storeInsufficient
                      : l.storePending,
                ),
              if (widget.account?.identity != null &&
                  app.pendingVerifiedHint(widget.account!.identity!.id) != null)
                TextButton(
                  onPressed: active || widget.endless != null ? null : _recover,
                  child: Text(l.storeRecover),
                ),
            ],
          ),
          Column(
            key: const ValueKey('art24-providers'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FinalStoreSection(
                title: tr ? 'Paketler' : 'Packs',
                icon: Icons.inventory_2_rounded,
                children: [
                  FinalStoreProduct(
                    asset: 'credits',
                    title: tr ? 'Kredi paketi' : 'Credit pack',
                    description: packAvailable
                        ? (tr
                              ? 'Bağlı mağaza hesabı için kaynak paketi.'
                              : 'Resource pack for your linked store account.')
                        : (tr
                              ? 'Şu anda satışta paket yok.'
                              : 'No pack is available for purchase.'),
                    actionLabel: packAvailable
                        ? _purchases!.products.first.price
                        : unavailable,
                    onPressed: active || !packAvailable ? null : _buyPack,
                  ),
                ],
              ),
              FinalStoreSection(
                title: tr ? 'Ödüllü içerikler' : 'Rewarded content',
                icon: Icons.card_giftcard_rounded,
                children: [
                  FinalStoreProduct(
                    asset: 'video',
                    title: tr ? 'İsteğe bağlı ödül' : 'Optional reward',
                    description: _rewarded == null
                        ? (tr
                              ? 'Reklam ödülleri henüz etkin değil.'
                              : 'Ad rewards are not enabled yet.')
                        : (tr
                              ? 'Ödüllü videoyu isteğinle izle.'
                              : 'Choose to watch a rewarded video.'),
                    actionLabel: _rewarded == null
                        ? unavailable
                        : (tr ? 'İzle' : 'Watch'),
                    onPressed: active || _rewarded == null ? null : _reward,
                  ),
                  if (!canNative)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        tr
                            ? 'Gerçek ödeme ve reklam işlemleri kapalı.'
                            : 'Real payments and ads are disabled.',
                      ),
                    ),
                  if (canNative)
                    TextButton(
                      onPressed: active ? null : _refreshProviders,
                      child: Text(l.storeRefresh),
                    ),
                  if (_purchases != null || _rewarded != null)
                    Text(
                      _purchases?.phase == CommercePhase.finalized ||
                              _rewarded?.phase == CommercePhase.committed
                          ? l.storeCommitted
                          : l.storePending,
                    ),
                ],
              ),
            ],
          ),
          FinalStoreSection(
            key: const ValueKey('art24-history'),
            title: tr ? 'İşlem geçmişi' : 'Transaction history',
            icon: Icons.receipt_long_rounded,
            children: [
              ExpansionTile(
                title: Text(
                  tr
                      ? 'Sunucu işlemleri ve haklar'
                      : 'Server transactions and entitlements',
                ),
                children: [
                  if (online == null) Text(l.storeUnavailable),
                  TextButton(
                    onPressed: active || online == null
                        ? null
                        : () => _action(online.refresh),
                    child: Text(l.storeRefresh),
                  ),
                  if (widget.account?.identity != null &&
                      !app.verifiedHintReady(widget.account!.identity!.id)) ...[
                    Text(l.storeLinkRequirement),
                    if (widget.endless == null)
                      TextButton(
                        onPressed: active
                            ? null
                            : () => Navigator.pushNamed(context, '/online'),
                        child: Text(l.onlineAccount),
                      ),
                  ],
                  for (final e in entitlements)
                    ListTile(
                      title: Text(tr ? 'İpucu hakkı' : 'Hint entitlement'),
                      subtitle: Text(
                        e['status'] == 'available'
                            ? l.storeAvailable
                            : e['status'] == 'consumed'
                            ? l.storeConsumed
                            : l.storeReversed,
                      ),
                      trailing: e['status'] == 'available'
                          ? TextButton(
                              onPressed:
                                  active ||
                                      widget.endless?.validOwner != true ||
                                      widget.account?.identity == null ||
                                      !app.verifiedHintReady(
                                        widget.account!.identity!.id,
                                      )
                                  ? null
                                  : () => _consume(e['id'] as String),
                              child: Text(l.storeUse),
                            )
                          : null,
                    ),
                  for (final h in history)
                    ListTile(
                      title: Text(
                        '${h['purpose'] == 'purchase'
                            ? l.storeDebitEntry
                            : h['purpose'] == 'reversal'
                            ? l.storeReversed
                            : l.storeCreditEntry}: ${h['delta']}',
                      ),
                      subtitle: Text(
                        MaterialLocalizations.of(context).formatMediumDate(
                          DateTime.parse(h['created_at'] as String).toLocal(),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
