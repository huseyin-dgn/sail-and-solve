import 'dart:collection';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../development/physical_content_routing.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/harbor_support_page.dart';

const _ink = Color(0xFF133C53);
const _gold = Color(0xFFE5B65B);
const _paper = Color(0xFFFFEED0);
const _green = Color(0xFF176840);
const _red = Color(0xFFA13B30);

String _duration(int? milliseconds) {
  if (milliseconds == null) return '—';
  final s = milliseconds ~/ 1000;
  return '${s ~/ 3600}:${(s ~/ 60 % 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A bounded read-only projection of the active campaign. Saved attempts from
/// another campaign are not silently merged into these per-level records.
final class JourneyLogProjection {
  JourneyLogProjection(JourneyCampaign campaign, JourneyProgress progress) {
    final byId = {for (final l in campaign.levels) l.id: l};
    final newest = ListQueue<JourneyLevelResult>();
    for (final r in progress.records.values) {
      final level = byId[r.levelId];
      if (level == null || level.version != r.levelVersion) continue;
      if (newest.length == historyLimit) newest.removeFirst();
      newest.addLast(r);
      if (!r.won) continue;
      final best = records.putIfAbsent(level.id, () => JourneyLogBest(level));
      best.include(r);
    }
    recent = List.unmodifiable(newest.toList().reversed);
  }
  static const historyLimit = 10;
  final records = <EntityId, JourneyLogBest>{};
  late final List<JourneyLevelResult> recent;
}

final class JourneyLogBest {
  JourneyLogBest(this.level);
  final JourneyLevel level;
  int? stars, moves, milliseconds;
  void include(JourneyLevelResult r) {
    final award = r.stars;
    if (award != null &&
        (level.stars == null || award.policyVersion == level.stars!.version) &&
        (stars == null || award.count > stars!))
      stars = award.count;
    if (moves == null || r.moves < moves!) moves = r.moves;
    final time = r.activeMilliseconds;
    if (time != null && (milliseconds == null || time < milliseconds!)) {
      milliseconds = time;
    }
  }
}

class PlayerStatisticsScreen extends StatefulWidget {
  const PlayerStatisticsScreen({super.key});
  @override
  State<PlayerStatisticsScreen> createState() => _PlayerStatisticsScreenState();
}

class _PlayerStatisticsScreenState extends State<PlayerStatisticsScreen> {
  bool _endless = false;
  String? _cohort;
  EntityId? _level;
  String? _owner;
  int? _epoch;
  PlayerProgression? _snapshot;
  JourneyLogProjection? _journey;
  JourneyCampaign? _campaign;
  bool _journeyError = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    PlayerProgression? p;
    try {
      if (app.journeyOwnerKey != null) p = app.playerProgression;
    } catch (_) {
      // Unreadable progression is not a set of zero statistics.
    }
    if (_owner != app.journeyOwnerKey || _epoch != app.ownerEpoch) {
      _owner = app.journeyOwnerKey;
      _epoch = app.ownerEpoch;
      _cohort = null;
      _level = null;
      _snapshot = null;
      _journey = null;
      _campaign = null;
      _journeyError = false;
    }
    if (!identical(_snapshot, p)) {
      _snapshot = p;
      _journey = null;
      _campaign = null;
      _journeyError = false;
    }
    if (p != null && !_endless && _journey == null && !_journeyError) {
      try {
        final campaign = PhysicalContentRouting.campaign();
        _journey = JourneyLogProjection(
          campaign,
          app.journeyProgress(campaign),
        );
        _campaign = campaign;
      } catch (_) {
        _journeyError = true;
      }
    }
    return HarborSupportPage(
      key: const ValueKey('player-statistics-screen'),
      title: tr ? 'Seyir defteri' : 'Captain’s log',
      icon: Icons.insights_rounded,
      compactHeader: true,
      child: p == null
          ? _Paper(child: Text(context.l10n.progressSaveError))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LogHeader(tr: tr),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ModeTab(
                        key: const ValueKey('statistics-journey'),
                        selected: !_endless,
                        label: 'Journey',
                        onPressed: () => setState(() => _endless = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ModeTab(
                        key: const ValueKey('statistics-endless'),
                        selected: _endless,
                        label: 'Endless',
                        onPressed: () => setState(() => _endless = true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ModeStatisticsCard(
                  stats: _endless ? p.endlessStatistics : p.journeyStatistics,
                  endless: _endless,
                  tr: tr,
                ),
                const SizedBox(height: 12),
                if (_endless) ..._endlessLog(p, tr) else ..._journeyLog(tr),
              ],
            ),
    );
  }

  List<Widget> _journeyLog(bool tr) {
    final log = _journey;
    final campaign = _campaign;
    if (_journeyError || log == null || campaign == null) {
      return [_Paper(child: Text(context.l10n.progressSaveError))];
    }
    final choices = log.records.values.toList()
      ..sort((a, b) => a.level.order.compareTo(b.level.order));
    final chosen = log.records[_level] ?? choices.firstOrNull;
    return [
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogTitle(
              tr ? 'Bölüm rekorları' : 'Chapter records',
              Icons.emoji_events_rounded,
            ),
            const SizedBox(height: 6),
            Text(
              tr
                  ? 'Aktif kampanya · Güncel bölüm sürümleri'
                  : 'Active campaign · Current chapter versions',
            ),
            if (chosen == null)
              _EmptyLog(
                tr
                    ? 'Henüz tamamlanan bölüm yok.'
                    : 'No completed chapters yet.',
              )
            else ...[
              DropdownButton<EntityId>(
                key: const ValueKey('statistics-chapter-selector'),
                isExpanded: true,
                value: chosen.level.id,
                dropdownColor: _paper,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                items: [
                  for (final b in choices)
                    DropdownMenuItem(
                      value: b.level.id,
                      child: Text(
                        _levelName(b.level),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) => setState(() => _level = id),
              ),
              Text(
                _levelName(chosen.level),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              _LogLine(
                Icons.star_rounded,
                tr ? 'En iyi yıldız' : 'Best stars',
                chosen.stars == null ? '—' : '${chosen.stars}/3',
              ),
              _LogLine(
                Icons.route_rounded,
                tr ? 'En az hamle' : 'Fewest moves',
                '${chosen.moves ?? '—'}',
              ),
              _LogLine(
                Icons.timer_rounded,
                tr ? 'En iyi süre' : 'Best time',
                _duration(chosen.milliseconds),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogTitle(
              tr ? 'Son bölüm denemeleri' : 'Recent chapter attempts',
              Icons.history_rounded,
            ),
            const SizedBox(height: 6),
            Text(
              tr
                  ? 'Aktif kampanyadan en çok ${JourneyLogProjection.historyLimit} kayıt.'
                  : 'Up to ${JourneyLogProjection.historyLimit} entries from the active campaign.',
            ),
            if (log.recent.isEmpty)
              _EmptyLog(tr ? 'Henüz kayıt yok.' : 'No recorded attempts yet.'),
            for (final r in log.recent)
              _LogEntry(
                title: _levelName(campaign.level(r.levelId)!),
                status: r.won
                    ? (tr ? 'Kazanıldı' : 'Won')
                    : (tr ? 'Kaybedildi' : 'Lost'),
                color: r.won ? _green : _red,
                details:
                    '${tr ? 'Hamle' : 'Moves'}: ${r.moves} · ${tr ? 'Hedef' : 'Goals'}: ${r.completedGoals}/${r.initialGoals} · ${_duration(r.activeMilliseconds)}',
              ),
          ],
        ),
      ),
    ];
  }

  String _levelName(JourneyLevel level) {
    String name;
    try {
      name = PrototypeL10n(context).t(level.nameKey);
    } catch (_) {
      name = level.id.value;
    }
    return '${level.order + 1}. $name';
  }

  List<Widget> _endlessLog(PlayerProgression p, bool tr) {
    final keys = p.records.keys.toList()..sort();
    final selected = keys.contains(_cohort) ? _cohort : keys.firstOrNull;
    final bucket = p.records[selected];
    String best(PersonalRecordKind kind) {
      final r = bucket?[kind];
      if (r == null) return '—';
      final value = recordValue(r, kind);
      return kind == PersonalRecordKind.activeTime
          ? _duration(value)
          : '$value';
    }

    final history = selected == null
        ? p.recent.take(10)
        : p.recent.where((r) => r.comparisonKey == selected).take(10);
    return [
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogTitle(
              tr ? 'Kişisel rekorlar' : 'Personal records',
              Icons.emoji_events_rounded,
            ),
            const SizedBox(height: 6),
            Text(
              tr
                  ? 'Rekorlar yalnız aynı içerik ve skor kuralları içinde karşılaştırılır.'
                  : 'Records are compared only within matching content and scoring rules.',
            ),
            if (selected == null)
              _EmptyLog(
                tr ? 'Henüz bir sefer rekoru yok.' : 'No run records yet.',
              )
            else ...[
              DropdownButton<String>(
                key: const ValueKey('statistics-cohort-selector'),
                isExpanded: true,
                value: selected,
                dropdownColor: _paper,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                items: [
                  for (var i = 0; i < keys.length; i++)
                    DropdownMenuItem(
                      value: keys[i],
                      child: Text('${tr ? 'Kural grubu' : 'Ruleset'} ${i + 1}'),
                    ),
                ],
                onChanged: (value) => setState(() => _cohort = value),
              ),
              Text(selected, style: const TextStyle(fontSize: 11)),
              _LogLine(
                Icons.emoji_events_rounded,
                tr ? 'En yüksek skor' : 'Best score',
                best(PersonalRecordKind.score),
                valueKey: const ValueKey('statistics-best-score'),
              ),
              _LogLine(
                Icons.waves_rounded,
                tr ? 'En çok dalga' : 'Most waves',
                best(PersonalRecordKind.waves),
              ),
              _LogLine(
                Icons.directions_boat_rounded,
                tr ? 'En çok gemi' : 'Most ships',
                best(PersonalRecordKind.ships),
              ),
              _LogLine(
                Icons.inventory_2_rounded,
                tr ? 'En çok yük hedefi' : 'Most cargo goals',
                best(PersonalRecordKind.obligations),
              ),
              _LogLine(
                Icons.flag_rounded,
                tr ? 'En ileri aşama' : 'Furthest stage',
                best(PersonalRecordKind.stage),
              ),
              _LogLine(
                Icons.timer_rounded,
                tr ? 'En uzun sefer' : 'Longest run',
                best(PersonalRecordKind.activeTime),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogTitle(
              tr ? 'Son seferler' : 'Recent runs',
              Icons.history_rounded,
            ),
            const SizedBox(height: 6),
            Text(
              tr
                  ? 'Saklanan geçmişten, seçili kural grubunda en çok 10 sefer.'
                  : 'Up to 10 retained runs from the selected ruleset.',
            ),
            if (history.isEmpty)
              _EmptyLog(tr ? 'Henüz kayıt yok.' : 'No retained runs yet.'),
            for (final r in history)
              _LogEntry(
                title: '${tr ? 'Skor' : 'Score'}: ${r.score}',
                status: r.reason == EndlessEndReason.gameLoss
                    ? (tr ? 'Kaybedildi' : 'Lost')
                    : (tr ? 'Sonlandırıldı' : 'Ended'),
                color: r.reason == EndlessEndReason.gameLoss ? _red : _ink,
                details:
                    '${tr ? 'Gemi' : 'Ships'}: ${r.metrics[PlayerMetric.ships] ?? 0} · ${tr ? 'Hamle' : 'Moves'}: ${r.metrics[PlayerMetric.moves] ?? 0} · ${_duration(r.metrics[PlayerMetric.activeMilliseconds])}',
              ),
          ],
        ),
      ),
    ];
  }
}

class ModeStatisticsCard extends StatelessWidget {
  const ModeStatisticsCard({
    required this.stats,
    required this.endless,
    required this.tr,
    super.key,
  });
  final ModeStatistics stats;
  final bool endless, tr;
  @override
  Widget build(BuildContext context) {
    final rate = stats.runs == 0
        ? '—'
        : '${(100 * stats.wins / stats.runs).toStringAsFixed(1)}%';
    return _Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LogTitle(
            tr ? 'Kayıtlı istatistikler' : 'Recorded statistics',
            Icons.insights_rounded,
          ),
          if (!stats.completeHistory) ...[
            const SizedBox(height: 8),
            Text(
              tr
                  ? 'Eski kayıtlar eksik olabilir. Bu sayılar tüm geçmişi kapsamayabilir.'
                  : 'Older saves may be incomplete. These totals may not cover all past play.',
              key: const ValueKey('statistics-incomplete-history'),
              style: const TextStyle(color: _red, fontWeight: FontWeight.w700),
            ),
          ],
          _LogLine(
            Icons.sailing_rounded,
            endless
                ? (tr ? 'Toplam sefer' : 'Total runs')
                : (tr ? 'Toplam deneme' : 'Total attempts'),
            '${stats.runs}',
            valueKey: const ValueKey('statistics-runs'),
          ),
          if (!endless) ...[
            _LogLine(
              Icons.emoji_events_rounded,
              tr ? 'Kazanılan' : 'Wins',
              '${stats.wins}',
            ),
            _LogLine(
              Icons.percent_rounded,
              tr ? 'Kayıtlı kazanma oranı' : 'Recorded win rate',
              rate,
            ),
          ] else
            _LogLine(
              Icons.flag_rounded,
              tr ? 'Manuel sonlandırılan' : 'Manually ended',
              '${stats.runs - stats.losses - stats.wins}',
            ),
          _LogLine(
            Icons.close_rounded,
            tr ? 'Kaybedilen' : 'Losses',
            '${stats.losses}',
          ),
          _LogLine(
            Icons.inventory_2_rounded,
            tr ? 'Taşınan konteyner' : 'Containers shipped',
            '${stats.value(PlayerMetric.physicalCargo)}',
            valueKey: const ValueKey('statistics-cargo'),
          ),
          _LogLine(
            Icons.directions_boat_rounded,
            tr ? 'Ayrılan gemi' : 'Ships departed',
            '${stats.value(PlayerMetric.ships)}',
          ),
          _LogLine(
            Icons.route_rounded,
            tr ? 'Toplam hamle' : 'Total moves',
            '${stats.value(PlayerMetric.moves)}',
          ),
          _LogLine(
            Icons.timer_rounded,
            tr ? 'Toplam aktif süre' : 'Total active time',
            _duration(stats.value(PlayerMetric.activeMilliseconds)),
          ),
          if (endless)
            _LogLine(
              Icons.waves_rounded,
              tr ? 'Tamamlanan dalga' : 'Waves completed',
              '${stats.value(PlayerMetric.waves)}',
            )
          else
            _LogLine(
              Icons.star_rounded,
              tr ? 'Kazanılan yıldız' : 'Stars earned',
              '${stats.value(PlayerMetric.stars)}',
            ),
        ],
      ),
    );
  }
}

class _LogHeader extends StatelessWidget {
  const _LogHeader({required this.tr});
  final bool tr;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF2E7590), Color(0xFF10394F)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _gold, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x44001424), offset: Offset(0, 3)),
      ],
    ),
    child: Row(
      children: [
        Image.asset(
          'assets/art/compass.webp',
          width: 58,
          height: 58,
          fit: BoxFit.contain,
          cacheWidth: 116,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.explore_rounded, color: _gold, size: 50),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr ? 'KAPTANIN SEYİR DEFTERİ' : 'CAPTAIN’S LOGBOOK',
                style: const TextStyle(
                  color: _paper,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr
                    ? 'Seferler, rekorlar ve ilerleme'
                    : 'Voyages, records and progress',
                style: const TextStyle(color: _paper, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.selected,
    required this.label,
    required this.onPressed,
    super.key,
  });
  final bool selected;
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: selected ? _green : _ink,
        foregroundColor: _paper,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        side: BorderSide(color: _gold, width: selected ? 2 : 1),
      ),
      onPressed: onPressed,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF6E4), _paper, Color(0xFFF0D9AD)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      border: Border.all(color: _gold, width: 1.5),
      borderRadius: BorderRadius.circular(15),
      boxShadow: const [
        BoxShadow(color: Color(0xFF926D3D), offset: Offset(0, 3)),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: _ink, fontSize: 13),
        child: child,
      ),
    ),
  );
}

class _LogTitle extends StatelessWidget {
  const _LogTitle(this.title, this.icon);
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _ink,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _gold),
    ),
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          Icon(icon, color: _gold, size: 21),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: _paper,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LogLine extends StatelessWidget {
  const _LogLine(this.icon, this.label, this.value, {this.valueKey});
  final IconData icon;
  final String label, value;
  final Key? valueKey;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 7),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0x40A78149))),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFFA76C21), size: 20),
        const SizedBox(width: 7),
        Expanded(flex: 3, child: Text(label)),
        const SizedBox(width: 5),
        Expanded(
          flex: 2,
          child: Text(
            value,
            key: valueKey,
            textAlign: TextAlign.end,
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
}

class _EmptyLog extends StatelessWidget {
  const _EmptyLog(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(message, textAlign: TextAlign.center),
  );
}

class _LogEntry extends StatelessWidget {
  const _LogEntry({
    required this.title,
    required this.status,
    required this.color,
    required this.details,
  });
  final String title, status, details;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 7),
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: const Color(0xAFFFFFFF),
      border: Border.all(color: const Color(0xFFCDB283)),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(
          status,
          style: TextStyle(color: color, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(details),
      ],
    ),
  );
}
