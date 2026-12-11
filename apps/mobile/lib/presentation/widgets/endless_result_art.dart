// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../localization.dart';
import 'harbor_stage.dart';

/// Never classify a technical failure or a manual end as a gameplay loss.
bool isEndlessGameLoss(GameState state) =>
    state.mode == GameMode.endless &&
    state.status == GameSessionStatus.lost &&
    state.outcome?.kind == GameOutcomeKind.lost &&
    !state.runtime.ended &&
    state.runtime.endlessIssue == null;

/// ART-14/15. A deliberately finished Endless run is not a Journey victory.
/// Only a durable settlement can supply score, XP, currency or a new record.
class EndlessResultArt extends StatelessWidget {
  const EndlessResultArt({
    required this.tr,
    required this.state,
    required this.settlement,
    required this.onMenu,
    required this.onContinue,
    this.profileName,
    this.lossSaved = false,
    this.onRetrySave,
    super.key,
  });

  final bool tr;
  final GameState state;
  final PlayerSettlement? settlement;
  final String? profileName;
  final VoidCallback onMenu, onContinue;
  final bool lossSaved;
  final VoidCallback? onRetrySave;

  static const _red = Color(0xFF9E302A);
  static const _navy = Color(0xFF103F5C);
  static const _cream = Color(0xFFFFE9C5);
  static const _gold = Color(0xFFE9BC73);
  static const _ink = Color(0xFF163A50);

  String _number(int? value) {
    if (value == null) return '—';
    final raw = value.toString();
    final separator = tr ? '.' : ',';
    return raw.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => separator,
    );
  }

  String _time(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final minutes = seconds ~/ 60;
    return '${minutes.toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  String _lossReason() => switch (state.outcome?.reason) {
    GameOutcomeReason.timeLimitReached => tr ? 'Süre doldu.' : 'Time ran out.',
    GameOutcomeReason.moveLimitReached =>
      tr ? 'Hamle sınırına ulaşıldı.' : 'Move limit reached.',
    GameOutcomeReason.noLegalMoves =>
      tr ? 'Uygun hamle kalmadı.' : 'No legal moves remain.',
    _ => tr ? 'Sefer sona erdi.' : 'The voyage ended.',
  };

  @override
  Widget build(BuildContext context) {
    final lost = isEndlessGameLoss(state);
    final ready = !lost || lossSaved;
    final s = ready ? settlement : null;
    final result = s?.endlessResult;
    final stats = EndlessStatistics(state);
    final best = s == null || result == null
        ? null
        : s
              .after
              .records[result.comparisonKey]?[PersonalRecordKind.score]
              ?.score;
    final newRecord =
        s != null &&
        result != null &&
        !s.duplicate &&
        s.newRecords.contains(PersonalRecordKind.score);
    return Material(
      color: _navy,
      child: LayoutBuilder(
        builder: (context, viewport) => Center(
          child: SizedBox(
            width: harborStageWidth(viewport),
            height: viewport.maxHeight,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Image(
                    image: AssetImage('assets/art/voyage_full_scene.webp'),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: lost
                            ? const [
                                Color(0xC522273A),
                                Color(0x8841202B),
                                Color(0xDD102D43),
                              ]
                            : const [
                                Color(0x180B304A),
                                Color(0x110B304A),
                                Color(0xB0113852),
                              ],
                        stops: const [0, .35, 1],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: LayoutBuilder(
                      builder: (context, safe) => SingleChildScrollView(
                        key: const ValueKey('art14-result-scroll'),
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (safe.maxHeight - 22)
                                .clamp(0.0, double.infinity)
                                .toDouble(),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const HarborPageLogo(height: 52),
                                  if (s != null) ...[
                                    const SizedBox(height: 4),
                                    _ProfileStrip(
                                      name: profileName,
                                      level:
                                          '${tr ? 'Seviye' : 'Level'} ${s.xpAward.after.level}',
                                      balance: _number(s.after.wallet.balance),
                                      tr: tr,
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  _ResultTitle(tr: tr, lost: lost),
                                  if (lost) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.asset(
                                        'assets/art/endless_loss_harbor.webp',
                                        width: double.infinity,
                                        height: (safe.maxHeight * .12)
                                            .clamp(58.0, 104.0)
                                            .toDouble(),
                                        fit: BoxFit.cover,
                                        excludeFromSemantics: true,
                                        filterQuality: FilterQuality.low,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _lossReason(),
                                      key: const ValueKey('art15-loss-reason'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _cream,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ] else
                                    SizedBox(
                                      height: (safe.maxHeight * .09)
                                          .clamp(22.0, 76.0)
                                          .toDouble(),
                                    ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _ResultPanel(
                                    title: tr
                                        ? 'Sefer Sonucu'
                                        : 'Voyage results',
                                    child: LayoutBuilder(
                                      builder: (context, bounds) {
                                        final wide =
                                            bounds.maxWidth >= 330 &&
                                            MediaQuery.textScalerOf(context)
                                                    .scale(14) <=
                                                17;
                                        final columns = wide ? 4 : 2;
                                        final width =
                                            (bounds.maxWidth -
                                                (columns - 1) * 6) /
                                            columns;
                                        return Wrap(
                                          spacing: 6,
                                          runSpacing: 10,
                                          children: [
                                            _MetricCell(
                                              width: width,
                                              label: tr
                                                  ? 'Taşınan konteyner'
                                                  : 'Shipped cargo',
                                              value: _number(
                                                stats.physicalShipped,
                                              ),
                                              icon: Icons.inventory_2_rounded,
                                              valueKey: const ValueKey(
                                                'art14-cargo',
                                              ),
                                            ),
                                            _MetricCell(
                                              width: width,
                                              label: tr
                                                  ? 'Tamamlanan gemi'
                                                  : 'Departed ships',
                                              value: _number(
                                                stats.departedShips,
                                              ),
                                              icon:
                                                  Icons.directions_boat_rounded,
                                              valueKey: const ValueKey(
                                                'art14-ships',
                                              ),
                                            ),
                                            _MetricCell(
                                              width: width,
                                              label: tr
                                                  ? 'Toplam hamle'
                                                  : 'Moves',
                                              value: _number(state.movesUsed),
                                              icon: Icons.swap_horiz_rounded,
                                              valueKey: const ValueKey(
                                                'art14-moves',
                                              ),
                                            ),
                                            _MetricCell(
                                              width: width,
                                              label: tr
                                                  ? 'Süre'
                                                  : 'Active time',
                                              value: _time(
                                                stats.activeMilliseconds,
                                              ),
                                              icon: Icons.timer_outlined,
                                              valueKey: const ValueKey(
                                                'art14-time',
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${tr ? 'Tamamlanan dalga' : 'Completed waves'}: ${_number(stats.completedWaves)} · ${tr ? 'Aşama' : 'Stage'}: ${_number(stats.stage + 1)}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: _cream,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  _ScoreStrip(
                                    tr: tr,
                                    score: _number(result?.score),
                                    best: _number(best),
                                    newRecord: newRecord,
                                  ),
                                  const SizedBox(height: 10),
                                  _ResultPanel(
                                    title: tr
                                        ? 'Kazanılan Ödüller'
                                        : 'Earned rewards',
                                    child: s == null || result == null
                                        ? Text(
                                            tr
                                                ? 'Bu sefer için kayıtlı ödül bilgisi yok.'
                                                : 'No recorded rewards for this run.',
                                            textAlign: TextAlign.center,
                                            key: const ValueKey(
                                              'art14-no-rewards',
                                            ),
                                            style: const TextStyle(color: _ink),
                                          )
                                        : Column(
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: _RewardCell(
                                                      icon: Icons
                                                          .monetization_on_rounded,
                                                      label: tr
                                                          ? 'Liman parası'
                                                          : 'Harbor credits',
                                                      value:
                                                          '+${_number(s.currency)}',
                                                      valueKey: const ValueKey(
                                                        'art14-currency',
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: _RewardCell(
                                                      icon: Icons.star_rounded,
                                                      label: 'XP',
                                                      value:
                                                          '+${_number(s.xpAward.amount)}',
                                                      valueKey: const ValueKey(
                                                        'art14-xp',
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              for (final id
                                                  in s.newAchievements)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 4,
                                                      ),
                                                  child: Text(
                                                    context.l10n
                                                        .progressAchievementName(
                                                          'achievement_$id',
                                                        ),
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: _ink,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              if (s.after.rewards.values.any(
                                                (r) => !r.claimed,
                                              ))
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 4,
                                                      ),
                                                  child: Text(
                                                    '${context.l10n.progressRewards}: ${s.after.rewards.values.where((r) => !r.claimed).length}',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: _ink,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (!ready) ...[
                                    _ResultPanel(
                                      title: tr ? 'Sefer kaydı' : 'Voyage save',
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            onRetrySave == null
                                                ? (tr
                                                      ? 'Sonuç kaydediliyor…'
                                                      : 'Saving result…')
                                                : (tr
                                                      ? 'Kayıt başarısız. Sefer verileri korunuyor.'
                                                      : 'Save failed. Run data is retained.'),
                                            key: const ValueKey(
                                              'art15-save-status',
                                            ),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(color: _ink),
                                          ),
                                          if (onRetrySave != null) ...[
                                            const SizedBox(height: 6),
                                            _ResultButton(
                                              actionKey: const ValueKey(
                                                'art15-retry-save',
                                              ),
                                              icon: Icons.refresh_rounded,
                                              label: tr
                                                  ? 'Kaydı yeniden dene'
                                                  : 'Retry save',
                                              color: _navy,
                                              onPressed: onRetrySave,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  LayoutBuilder(
                                    builder: (context, bounds) {
                                      final menu = _ResultButton(
                                        actionKey: ValueKey(
                                          lost
                                              ? 'art15-main-menu'
                                              : 'art14-main-menu',
                                        ),
                                        icon: Icons.home_rounded,
                                        label: tr ? 'Ana Menü' : 'Main menu',
                                        color: _navy,
                                        onPressed: ready ? onMenu : null,
                                      );
                                      final next = _ResultButton(
                                        actionKey: ValueKey(
                                          lost
                                              ? 'art15-retry'
                                              : 'endless-result-close',
                                        ),
                                        icon: lost
                                            ? Icons.refresh_rounded
                                            : Icons.play_arrow_rounded,
                                        label: lost
                                            ? (tr ? 'Tekrar Dene' : 'Try again')
                                            : (tr ? 'Devam Et' : 'Continue'),
                                        color: lost
                                            ? _red
                                            : const Color(0xFF187548),
                                        onPressed: ready ? onContinue : null,
                                      );
                                      return bounds.maxWidth >= 300 &&
                                              MediaQuery.textScalerOf(context)
                                                      .scale(16) <=
                                                  19
                                          ? Row(
                                              children: [
                                                Expanded(child: menu),
                                                const SizedBox(width: 8),
                                                Expanded(child: next),
                                              ],
                                            )
                                          : Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                next,
                                                const SizedBox(height: 8),
                                                menu,
                                              ],
                                            );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultTitle extends StatelessWidget {
  const _ResultTitle({required this.tr, required this.lost});
  final bool tr, lost;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    decoration: BoxDecoration(
      color: lost ? EndlessResultArt._red : EndlessResultArt._navy,
      gradient: lost
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFC14D37), Color(0xFF741F25)],
            )
          : null,
      border: Border.all(color: EndlessResultArt._gold, width: 2),
      borderRadius: BorderRadius.circular(23),
      boxShadow: const [
        BoxShadow(color: Color(0x550A283B), offset: Offset(0, 3)),
      ],
    ),
    child: Column(
      children: [
        if (lost)
          Image.asset(
            'assets/art/game_lifebuoy.webp',
            height: 56,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          )
        else
          const Icon(
            Icons.emoji_events_rounded,
            color: EndlessResultArt._gold,
            size: 39,
          ),
        const SizedBox(height: 4),
        Text(
          lost
              ? (tr ? 'KAYBETTİNİZ!' : 'VOYAGE LOST!')
              : (tr ? 'SEFER TAMAMLANDI!' : 'VOYAGE COMPLETE!'),
          key: ValueKey(lost ? 'art15-title' : 'art14-title'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: EndlessResultArt._cream,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
        const Icon(
          Icons.anchor_rounded,
          color: EndlessResultArt._gold,
          size: 18,
        ),
      ],
    ),
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
    decoration: BoxDecoration(
      color: EndlessResultArt._cream,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: EndlessResultArt._gold, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
          decoration: BoxDecoration(
            color: EndlessResultArt._navy,
            border: Border.all(color: EndlessResultArt._gold),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: EndlessResultArt._cream,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 9),
        child,
      ],
    ),
  );
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.valueKey,
  });
  final double width;
  final String label, value;
  final IconData icon;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      children: [
        Icon(icon, color: EndlessResultArt._navy, size: 27),
        const SizedBox(height: 3),
        Text(
          value,
          key: valueKey,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: EndlessResultArt._ink,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: EndlessResultArt._ink,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _RewardCell extends StatelessWidget {
  const _RewardCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueKey,
  });
  final IconData icon;
  final String label, value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(
        icon,
        color: icon == Icons.star_rounded
            ? const Color(0xFF1478A8)
            : const Color(0xFFB77B1C),
        size: 32,
      ),
      Text(
        value,
        key: valueKey,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: EndlessResultArt._ink,
          fontSize: 20,
          fontWeight: FontWeight.w900,
        ),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: EndlessResultArt._ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _ScoreStrip extends StatelessWidget {
  const _ScoreStrip({
    required this.tr,
    required this.score,
    required this.best,
    required this.newRecord,
  });
  final bool tr, newRecord;
  final String score, best;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scoreCard = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: EndlessResultArt._navy,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: EndlessResultArt._gold, width: 2),
        ),
        child: Column(
          children: [
            Text(
              tr ? 'Skorunuz' : 'Your score',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: EndlessResultArt._cream,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              score,
              key: const ValueKey('endless-player-score'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: EndlessResultArt._gold,
                fontWeight: FontWeight.w900,
                fontSize: 24,
              ),
            ),
          ],
        ),
      );
      // Paper note is a cheap, static widget, not a baked-in record number.
      final note = Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0D4),
              border: Border.all(color: const Color(0xFFCAA772), width: 2),
              borderRadius: BorderRadius.circular(7),
              boxShadow: const [
                BoxShadow(color: Color(0x3308212E), offset: Offset(1, 3)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  newRecord
                      ? (tr ? 'Kişisel Rekor!' : 'New record!')
                      : (tr ? 'En iyi skor' : 'Best score'),
                  key: const ValueKey('art14-record-title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF922C28),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(
                  best,
                  key: const ValueKey('art14-record'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: EndlessResultArt._ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: const BoxDecoration(
              color: Color(0xFFB23E2D),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Color(0x553C2016), offset: Offset(1, 2)),
              ],
            ),
          ),
        ],
      );
      return bounds.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(14) <= 17
          ? Row(
              children: [
                Expanded(flex: 3, child: scoreCard),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: note),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [scoreCard, const SizedBox(height: 6), note],
            );
    },
  );
}

class _ProfileStrip extends StatelessWidget {
  const _ProfileStrip({
    required this.name,
    required this.level,
    required this.balance,
    required this.tr,
  });
  final String? name;
  final String level, balance;
  final bool tr;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 5,
    alignment: WrapAlignment.center,
    children: [
      _chip(
        Icons.person_rounded,
        '${name ?? (tr ? 'Kaptan' : 'Captain')} · $level',
      ),
      _chip(Icons.monetization_on_rounded, balance),
    ],
  );

  Widget _chip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: EndlessResultArt._navy,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EndlessResultArt._gold),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: EndlessResultArt._gold),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: EndlessResultArt._cream,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ResultButton extends StatelessWidget {
  const _ResultButton({
    required this.actionKey,
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });
  final Key actionKey;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    key: actionKey,
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: EndlessResultArt._cream,
      minimumSize: const Size(48, 50),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: EndlessResultArt._gold, width: 2),
      ),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
    onPressed: onPressed,
    child: Row(
      children: [
        Icon(icon, size: 23),
        const SizedBox(width: 5),
        Expanded(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}
