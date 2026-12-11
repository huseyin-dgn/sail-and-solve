// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_stage.dart';

/// ART-12: view-only composition; the caller owns session and navigation.
class EndlessEntryArt extends StatelessWidget {
  const EndlessEntryArt({
    required this.tr,
    required this.records,
    required this.onContinue,
    required this.onNewRun,
    required this.onAchievements,
    required this.onSettings,
    required this.onBack,
    super.key,
  });

  final bool tr;
  final EndlessEntryRecords? records;
  final VoidCallback? onContinue;
  final VoidCallback onNewRun, onAchievements, onSettings, onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _EndlessEntryPalette.navy,
      body: LayoutBuilder(
        builder: (context, viewport) => Center(
          child: SizedBox(
            key: const ValueKey('endless-entry-stage'),
            width: harborStageWidth(viewport),
            height: viewport.maxHeight,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Color(0xFF176786)),
                  const Image(
                    key: ValueKey('endless-entry-art'),
                    image: AssetImage('assets/art/voyage_full_scene.webp'),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x140B304A),
                          Color(0x000B304A),
                          Color(0x55103954),
                          Color(0x9910334C),
                        ],
                        stops: [0, .34, .64, 1],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: LayoutBuilder(
                      builder: (context, safe) => SingleChildScrollView(
                        key: const ValueKey('endless-entry-scroll'),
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
                                children: [
                                  Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 48,
                                        ),
                                        child: HarborPageLogo(height: 58),
                                      ),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: IconButton(
                                          tooltip: tr ? 'Geri dön' : 'Go back',
                                          style: IconButton.styleFrom(
                                            backgroundColor:
                                                _EndlessEntryPalette.navy,
                                            foregroundColor:
                                                _EndlessEntryPalette.cream,
                                            side: const BorderSide(
                                              color: _EndlessEntryPalette.gold,
                                            ),
                                          ),
                                          onPressed: onBack,
                                          icon: const Icon(
                                            Icons.arrow_back_rounded,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  _EndlessEntryTitle(tr: tr),
                                  // Preserve a visible slice of the harbor.
                                  SizedBox(
                                    height: (safe.maxHeight * .15)
                                        .clamp(42.0, 128.0)
                                        .toDouble(),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _EndlessRecordPanel(tr: tr, records: records),
                                  const SizedBox(height: 12),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: _EndlessEntryButton(
                                      buttonKey: const ValueKey(
                                        'endless-continue',
                                      ),
                                      label: tr ? 'DEVAM ET' : 'CONTINUE',
                                      icon: Icons.play_arrow_rounded,
                                      color: _EndlessEntryPalette.teal,
                                      onPressed: onContinue,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: _EndlessEntryButton(
                                      buttonKey: const ValueKey('endless-new'),
                                      label: tr ? 'YENİ OYUN' : 'NEW RUN',
                                      icon: Icons.restart_alt_rounded,
                                      color: _EndlessEntryPalette.coral,
                                      onPressed: onNewRun,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  LayoutBuilder(
                                    builder: (context, bounds) {
                                      final achievements = _EndlessEntryButton(
                                        buttonKey: const ValueKey(
                                          'endless-achievements',
                                        ),
                                        label: tr
                                            ? 'BAŞARIMLAR'
                                            : 'ACHIEVEMENTS',
                                        icon: Icons.emoji_events_rounded,
                                        color: _EndlessEntryPalette.navy,
                                        compact: true,
                                        onPressed: onAchievements,
                                      );
                                      final settings = _EndlessEntryButton(
                                        buttonKey: const ValueKey(
                                          'endless-settings',
                                        ),
                                        label: tr ? 'AYARLAR' : 'SETTINGS',
                                        icon: Icons.settings_rounded,
                                        color: _EndlessEntryPalette.navy,
                                        compact: true,
                                        onPressed: onSettings,
                                      );
                                      final wide =
                                          bounds.maxWidth >= 290 &&
                                          MediaQuery.textScalerOf(context)
                                                  .scale(16) <=
                                              20;
                                      return wide
                                          ? Row(
                                              children: [
                                                Expanded(child: achievements),
                                                const SizedBox(width: 8),
                                                Expanded(child: settings),
                                              ],
                                            )
                                          : Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                achievements,
                                                const SizedBox(height: 8),
                                                settings,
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

abstract final class _EndlessEntryPalette {
  static const navy = Color(0xFF123C57);
  static const ink = Color(0xFF10334A);
  static const gold = Color(0xFFE4BF81);
  static const cream = Color(0xFFFFEBCD);
  static const teal = Color(0xFF087A79);
  static const coral = Color(0xFFBC5034);
}

/// This is a presentation projection only. Persistent records survive history
/// pruning; the two totals describe the retained recent Endless runs, not the
/// mixed-mode lifetime counters or an invented lifetime Endless ledger.
final class EndlessEntryRecords {
  const EndlessEntryRecords({
    required this.best,
    required this.longestMilliseconds,
    required this.ships,
    required this.cargo,
    required this.runCount,
  });

  factory EndlessEntryRecords.fromProgression(PlayerProgression progression) {
    int? best, longest;
    for (final cohort in progression.records.values) {
      final score = cohort[PersonalRecordKind.score]?.score;
      final time = cohort[PersonalRecordKind.activeTime]
          ?.metrics[PlayerMetric.activeMilliseconds];
      if (score != null && (best == null || score > best)) best = score;
      if (time != null && (longest == null || time > longest)) longest = time;
    }
    var ships = 0, cargo = 0;
    for (final run in progression.recent) {
      ships += run.metrics[PlayerMetric.ships] ?? 0;
      cargo += run.metrics[PlayerMetric.physicalCargo] ?? 0;
    }
    return EndlessEntryRecords(
      best: best,
      longestMilliseconds: longest,
      ships: ships,
      cargo: cargo,
      runCount: progression.recent.length,
    );
  }

  final int? best, longestMilliseconds;
  final int ships, cargo, runCount;
}

String _endlessNumber(int? value, bool tr) => value == null
    ? '—'
    : value.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => tr ? '.' : ',',
      );

String _endlessDuration(int? milliseconds) {
  if (milliseconds == null) return '—';
  final seconds = milliseconds ~/ 1000;
  String two(int value) => value.toString().padLeft(2, '0');
  final minutes = two(seconds ~/ 60 % 60);
  final remainder = two(seconds % 60);
  final hours = seconds ~/ 3600;
  return hours == 0 ? '$minutes:$remainder' : '$hours:$minutes:$remainder';
}

class _EndlessEntryTitle extends StatelessWidget {
  const _EndlessEntryTitle({required this.tr});
  final bool tr;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      const ExcludeSemantics(
        child: SizedBox(
          width: 66,
          height: 66,
          child: CustomPaint(painter: _EndlessWheelPainter()),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 28, 14, 0),
        child: Container(
          key: const ValueKey('endless-entry-title'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          decoration: BoxDecoration(
            color: _EndlessEntryPalette.navy,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _EndlessEntryPalette.gold, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x550C2635), offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            children: [
              Text(
                tr ? 'SONSUZ SEFER' : 'ENDLESS VOYAGE',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _EndlessEntryPalette.cream,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .6,
                ),
              ),
              const ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 35,
                      child: Divider(color: _EndlessEntryPalette.gold),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7),
                      child: Icon(
                        Icons.anchor_rounded,
                        color: _EndlessEntryPalette.gold,
                        size: 19,
                      ),
                    ),
                    SizedBox(
                      width: 35,
                      child: Divider(color: _EndlessEntryPalette.gold),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _EndlessWheelPainter extends CustomPainter {
  const _EndlessWheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final gold = Paint()
      ..color = _EndlessEntryPalette.gold
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    const directions = [
      Offset(0, -1),
      Offset(.707, -.707),
      Offset(1, 0),
      Offset(.707, .707),
      Offset(0, 1),
      Offset(-.707, .707),
      Offset(-1, 0),
      Offset(-.707, -.707),
    ];
    canvas.drawCircle(
      center,
      radius * .66,
      Paint()
        ..color = const Color(0xFFB77735)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
    for (final direction in directions) {
      canvas.drawLine(
        center + direction * (radius * .20),
        center + direction * (radius * .90),
        gold,
      );
    }
    canvas.drawCircle(
      center,
      radius * .66,
      Paint()
        ..color = _EndlessEntryPalette.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawCircle(center, radius * .21, gold);
  }

  @override
  bool shouldRepaint(covariant _EndlessWheelPainter oldDelegate) => false;
}

class _EndlessRecordPanel extends StatelessWidget {
  const _EndlessRecordPanel({required this.tr, required this.records});
  final bool tr;
  final EndlessEntryRecords? records;

  @override
  Widget build(BuildContext context) {
    final data = records;
    final items = [
      _EndlessRecordCell(
        valueKey: const ValueKey('endless-personal-best'),
        icon: Icons.emoji_events_rounded,
        value: data == null
            ? (tr ? 'Kullanılamıyor' : 'Unavailable')
            : _endlessNumber(data.best, tr),
        label: tr ? 'En yüksek skor' : 'Best score',
      ),
      _EndlessRecordCell(
        valueKey: const ValueKey('endless-longest-run'),
        asset: 'assets/art/compass.webp',
        icon: Icons.explore_rounded,
        value: _endlessDuration(data?.longestMilliseconds),
        label: tr ? 'En uzun sefer' : 'Longest run',
      ),
      _EndlessRecordCell(
        valueKey: const ValueKey('endless-total-ships'),
        asset: 'assets/art/ship.webp',
        icon: Icons.directions_boat_rounded,
        value: _endlessNumber(data?.ships, tr),
        label: tr ? 'Toplam gemi' : 'Total ships',
      ),
      _EndlessRecordCell(
        valueKey: const ValueKey('endless-total-cargo'),
        asset: 'assets/art/container.webp',
        icon: Icons.inventory_2_rounded,
        value: _endlessNumber(data?.cargo, tr),
        label: tr ? 'Toplam konteyner' : 'Total cargo',
      ),
    ];
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
          decoration: BoxDecoration(
            color: _EndlessEntryPalette.navy,
            border: Border.all(color: _EndlessEntryPalette.gold, width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            tr ? 'KİŞİSEL REKOR' : 'PERSONAL RECORD',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _EndlessEntryPalette.cream,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          key: const ValueKey('endless-entry-record-panel'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(8, 11, 8, 10),
          decoration: BoxDecoration(
            color: _EndlessEntryPalette.cream,
            border: Border.all(color: _EndlessEntryPalette.gold, width: 2),
            borderRadius: BorderRadius.circular(19),
            boxShadow: const [
              BoxShadow(color: Color(0x550C2635), offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, bounds) {
                  final four =
                      bounds.maxWidth >= 320 &&
                      MediaQuery.textScalerOf(context).scale(16) <= 20;
                  Widget cells(List<_EndlessRecordCell> group) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < group.length; i++) ...[
                        if (i > 0)
                          Container(
                            width: 1,
                            height: 62,
                            color: const Color(0x55A77C49),
                          ),
                        Expanded(child: group[i]),
                      ],
                    ],
                  );
                  return four
                      ? cells(items)
                      : Column(
                          children: [
                            cells(items.sublist(0, 2)),
                            const Divider(color: Color(0x55A77C49)),
                            cells(items.sublist(2)),
                          ],
                        );
                },
              ),
              const SizedBox(height: 8),
              Text(
                data == null
                    ? (tr
                          ? 'Kayıtlar okunamadı.'
                          : 'Records could not be read.')
                    : (tr
                          ? 'Toplamlar son ${data.runCount} kayıtlı sefere aittir.'
                          : 'Totals cover the last ${data.runCount} saved runs.'),
                key: const ValueKey('endless-record-scope'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _EndlessEntryPalette.ink,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EndlessRecordCell extends StatelessWidget {
  const _EndlessRecordCell({
    required this.valueKey,
    required this.icon,
    required this.value,
    required this.label,
    this.asset,
  });
  final Key valueKey;
  final IconData icon;
  final String value, label;
  final String? asset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 32,
            width: 36,
            child: asset == null
                ? Icon(icon, color: const Color(0xFFAD721D), size: 30)
                : Image.asset(
                    asset!,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(icon, color: _EndlessEntryPalette.ink, size: 28),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              style: const TextStyle(
                color: _EndlessEntryPalette.ink,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _EndlessEntryPalette.ink,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _EndlessEntryButton extends StatelessWidget {
  const _EndlessEntryButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.compact = false,
  });
  final Key buttonKey;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      key: buttonKey,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: _EndlessEntryPalette.cream,
        disabledBackgroundColor: const Color(0xFF526E79),
        disabledForegroundColor: const Color(0xFFD0D9D9),
        minimumSize: Size(48, compact ? 48 : 57),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        shape: const StadiumBorder(),
        side: const BorderSide(color: _EndlessEntryPalette.gold, width: 2),
        textStyle: TextStyle(
          fontSize: compact ? 12 : 19,
          fontWeight: FontWeight.w900,
        ),
        elevation: 2,
        shadowColor: const Color(0x88132938),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(child: Icon(icon, size: compact ? 20 : 29)),
          const SizedBox(width: 7),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}
