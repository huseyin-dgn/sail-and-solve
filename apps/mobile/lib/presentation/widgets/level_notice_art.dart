// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_session.dart';
import '../app_scope.dart';
import '../localization.dart';
import 'harbor_commerce_art.dart';
import 'harbor_stage.dart';

/// ART-25: a durable receipt, not a reward grant. Visible at the menu only,
/// never interrupts a live game, and dismissal leaves the receipt unread.
class HarborLevelNoticeAction extends StatelessWidget {
  const HarborLevelNoticeAction({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    PlayerLevelNotice? notice;
    try {
      notice = app.pendingLevelNotice;
    } catch (_) {
      return Text(context.l10n.progressSaveError);
    }
    final owner = app.journeyOwnerKey;
    final epoch = app.ownerEpoch;
    if (notice == null || owner == null) return const SizedBox.shrink();
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton.icon(
        key: const ValueKey('art25-open-notice'),
        style: FilledButton.styleFrom(
          backgroundColor: commerceGold,
          foregroundColor: commerceNavy,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        ),
        icon: const Icon(Icons.workspace_premium_rounded),
        label: Text(
          tr
              ? 'Seviye atladın! · ${notice.afterLevel}'
              : 'Level up! · ${notice.afterLevel}',
          textAlign: TextAlign.center,
        ),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) =>
              HarborLevelNoticeDialog(app: app, owner: owner, epoch: epoch),
        ),
      ),
    );
  }
}

class HarborLevelNoticeDialog extends StatefulWidget {
  const HarborLevelNoticeDialog({
    required this.app,
    required this.owner,
    required this.epoch,
    super.key,
  });
  final AppSession app;
  final String owner;
  final int epoch;
  @override
  State<HarborLevelNoticeDialog> createState() =>
      _HarborLevelNoticeDialogState();
}

class _HarborLevelNoticeDialogState extends State<HarborLevelNoticeDialog> {
  bool _busy = false, _failed = false;
  bool get _valid =>
      widget.app.journeyOwnerKey == widget.owner &&
      widget.app.ownerEpoch == widget.epoch;

  Future<void> _acknowledge(PlayerLevelNotice shown) async {
    if (_busy || !_valid) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.app.acknowledgeLevelNotice(shown.id);
      if (!mounted) return;
      // A newer receipt is not consumed by acknowledging the older one.
      if (!_valid || widget.app.pendingLevelNotice == null) {
        if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.app,
    builder: (context, _) {
      final tr = Localizations.localeOf(context).languageCode == 'tr';
      PlayerLevelNotice? notice;
      var readFailed = false;
      try {
        if (_valid) notice = widget.app.pendingLevelNotice;
      } catch (_) {
        readFailed = true;
      }
      final current = notice;
      return Dialog(
        key: const ValueKey('art25-level-dialog'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF286B8B), Color(0xFF082B40)],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: commerceGold, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const HarborPageLogo(height: 48),
                    const SizedBox(height: 10),
                    if (current != null) ...[
                      const Center(
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          color: commerceGold,
                          size: 48,
                        ),
                      ),
                      Text(
                        tr ? 'SEVİYE ATLADIN!' : 'LEVEL UP!',
                        key: const ValueKey('art25-title'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: commerceCream,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: _LevelCrest(level: current.afterLevel, tr: tr),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${current.beforeLevel} → ${current.afterLevel}',
                        key: const ValueKey('art25-level-transition'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: commerceGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 12),
                      HarborCommerceCard(
                        title: tr ? 'Kazanımlar' : 'Earned',
                        icon: Icons.card_giftcard_rounded,
                        children: [
                          _NoticeMetric(
                            icon: Icons.star_rounded,
                            value: '+${current.xpDelta} XP',
                            valueKey: const ValueKey('art25-xp'),
                          ),
                          _NoticeMetric(
                            icon: Icons.monetization_on_rounded,
                            value:
                                '+${current.currency} ${context.l10n.progressCurrency}',
                            valueKey: const ValueKey('art25-currency'),
                          ),
                          Text(
                            tr
                                ? 'Bu kazanımlar hesabına zaten işlendi.'
                                : 'These earnings are already in your account.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                      if (_failed)
                        Text(
                          context.l10n.progressSaveError,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: commerceCream),
                        ),
                      FilledButton(
                        key: const ValueKey('art25-acknowledge'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF176A44),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: _busy ? null : () => _acknowledge(current),
                        child: Text(
                          tr ? 'DEVAM ET' : 'CONTINUE',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ] else
                      Text(
                        readFailed
                            ? context.l10n.progressSaveError
                            : tr
                            ? 'Bekleyen bildirim yok.'
                            : 'No pending notice.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: commerceCream),
                      ),
                    TextButton(
                      key: const ValueKey('art25-later'),
                      style: TextButton.styleFrom(
                        foregroundColor: commerceCream,
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: Text(
                        current == null
                            ? (tr ? 'Kapat' : 'Close')
                            : (tr ? 'Sonra' : 'Later'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _NoticeMetric extends StatelessWidget {
  const _NoticeMetric({
    required this.icon,
    required this.value,
    required this.valueKey,
  });
  final IconData icon;
  final String value;
  final Key valueKey;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFFAD7222), size: 25),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            style: const TextStyle(
              color: commerceNavy,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
        ),
      ],
    ),
  );
}

class _LevelCrest extends StatelessWidget {
  const _LevelCrest({required this.level, required this.tr});
  final int level;
  final bool tr;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 230),
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF966325), Color(0xFFFFEBA8), Color(0xFFC68D32)],
      ),
      borderRadius: BorderRadius.circular(40),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF297DA3), commerceNavy],
        ),
        borderRadius: BorderRadius.circular(35),
        border: Border.all(color: const Color(0xFFFFE1A0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr ? 'Seviye' : 'Level',
            style: const TextStyle(
              color: commerceCream,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '$level',
            key: const ValueKey('art25-level'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: commerceCream,
              fontSize: 48,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );
}
