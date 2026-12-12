// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_session.dart';
import '../app_scope.dart';
import '../localization.dart';
import 'harbor_approved_art.dart';
import 'harbor_celebration.dart';
import 'harbor_commerce_art.dart';
import 'harbor_reward_art.dart';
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
      return Dialog.fullscreen(
        key: const ValueKey('art25-level-dialog'),
        backgroundColor: commerceNavy,
        child: Stack(
          children: [
            const FinalArtBackdrop(),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: HarborResultLayout(
                    scrollKey: const ValueKey('art25-scroll'),
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const HarborPageLogo(height: 48),
                        const SizedBox(height: 12),
                        if (current != null) ...[
                          FinalArtHeading(
                            text: tr ? 'SEVİYE ATLADIN!' : 'LEVEL UP!',
                            textKey: const ValueKey('art25-title'),
                            large: true,
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: HarborCelebration(
                              emphasis: true,
                              child: _LevelCrest(
                                level: current.afterLevel,
                                tr: tr,
                              ),
                            ),
                          ),
                          Center(
                            child: FinalArtFrame(
                              paper: false,
                              radius: 22,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 7,
                              ),
                              child: Semantics(
                                label:
                                    '${current.beforeLevel} → ${current.afterLevel}',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '${current.beforeLevel}',
                                        style: const TextStyle(
                                          color: commerceCream,
                                          fontSize: 25,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      child: Icon(
                                        Icons.arrow_forward_rounded,
                                        color: commerceGold,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        '${current.afterLevel}',
                                        key: const ValueKey(
                                          'art25-level-transition',
                                        ),
                                        style: const TextStyle(
                                          color: commerceGold,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          HarborCelebration(
                            child: FinalArtFrame(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FinalArtHeading(
                                    text: tr ? 'Kazanımlar' : 'Earned',
                                    icon: Icons.card_giftcard_rounded,
                                  ),
                                  const SizedBox(height: 8),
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
                                  const SizedBox(height: 6),
                                  Text(
                                    tr
                                        ? 'Bu kazanımlar hesabına zaten işlendi.'
                                        : 'These earnings are already in your account.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: commerceNavy,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_failed)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                context.l10n.progressSaveError,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: commerceCream),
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
                      ],
                    ),
                    actions: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (current != null) ...[
                          FinalArtButton(
                            actionKey: const ValueKey('art25-acknowledge'),
                            label: tr ? 'DEVAM ET' : 'CONTINUE',
                            primary: true,
                            icon: Icons.play_arrow_rounded,
                            onPressed: _busy
                                ? null
                                : () => _acknowledge(current),
                          ),
                          const SizedBox(height: 8),
                        ],
                        FinalArtButton(
                          actionKey: const ValueKey('art25-later'),
                          label: current == null
                              ? (tr ? 'Kapat' : 'Close')
                              : (tr ? 'Sonra' : 'Later'),
                          icon: Icons.schedule_rounded,
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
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
        HarborRewardIcon(icon: icon, size: 44),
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
  Widget build(BuildContext context) => FinalArtEmblem(
    kind: FinalEmblemKind.shield,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr ? 'Seviye' : 'Level',
              style: const TextStyle(
                color: commerceCream,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '$level',
              key: const ValueKey('art25-level'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: commerceCream,
                fontSize: 58,
                fontWeight: FontWeight.w900,
                height: 1.0,
                shadows: [
                  Shadow(color: Color(0xFF05243A), offset: Offset(0, 3)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
