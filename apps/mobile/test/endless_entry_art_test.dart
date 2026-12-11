// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';
import 'package:mobile/presentation/theme/app_theme.dart';
import 'package:mobile/presentation/widgets/endless_entry_art.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

EndlessPlayerResult _run(
  String id, {
  required int score,
  required int time,
  required int ships,
  required int cargo,
  int version = 1,
}) => EndlessPlayerResult.fromJson({
  'id': id,
  'profile': 'captain',
  'configuration': 'test-endless',
  'contentVersion': 1,
  'provider': 'test-provider',
  'providerVersion': 1,
  'seed': 42,
  'policy': 'test-policy',
  'policyVersion': version,
  'score': score,
  'metrics': {
    'activeMilliseconds': time,
    'ships': ships,
    'physicalCargo': cargo,
  },
  'reason': 'playerEnded',
});

PlayerProgression _progression() {
  final old = _run('old-run', score: 5000, time: 750000, ships: 20, cargo: 100);
  final recent = _run(
    'recent-run',
    score: 1200,
    time: 500000,
    ships: 3,
    cargo: 24,
    version: 2,
  );
  final longer = _run(
    'longer-run',
    score: 900,
    time: 900000,
    ships: 4,
    cargo: 30,
    version: 2,
  );
  return PlayerProgression(
    profileId: 'captain',
    policyId: 'test-policy',
    policyVersion: 2,
    policySignature: 'test-signature',
    xpPolicyId: 'test-xp',
    xpPolicyVersion: 1,
    wallet: PlayerWallet(profileId: 'captain'),
    statistics: const {
      PlayerMetric.ships: 999,
      PlayerMetric.physicalCargo: 9999,
    },
    recent: [longer, recent],
    records: {
      old.comparisonKey: {
        PersonalRecordKind.score: old,
        PersonalRecordKind.activeTime: old,
      },
      recent.comparisonKey: {
        PersonalRecordKind.score: recent,
        PersonalRecordKind.activeTime: longer,
      },
    },
  );
}

void _viewport(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

Future<void> _tap(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey(key));
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

String? _value(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(ValueKey(key))).data;

void main() {
  test('ART-12 preserves independent records and labels retained totals', () {
    final data = EndlessEntryRecords.fromProgression(_progression());
    expect(data.best, 5000);
    expect(data.longestMilliseconds, 900000);
    expect(data.ships, 7);
    expect(data.cargo, 54);
    expect(data.runCount, 2);
  });

  for (final (size, scale, tr) in [
    (const Size(393, 852), 1.0, true),
    (const Size(320, 568), 2.0, true),
    (const Size(800, 360), 1.0, false),
    (const Size(768, 1024), 2.0, false),
  ]) {
    testWidgets('ART-12 layout $size / $scale / TR=$tr', (t) async {
      _viewport(t, size);
      var starts = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: EndlessEntryArt(
            tr: tr,
            records: EndlessEntryRecords.fromProgression(_progression()),
            onContinue: null,
            onNewRun: () => starts++,
            onAchievements: () {},
            onSettings: () {},
            onBack: () {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('endless-entry-title')), findsOneWidget);
      expect(_value(t, 'endless-personal-best'), tr ? '5.000' : '5,000');
      expect(_value(t, 'endless-longest-run'), '15:00');
      expect(_value(t, 'endless-total-ships'), '7');
      expect(_value(t, 'endless-total-cargo'), '54');
      expect(
        _value(t, 'endless-record-scope'),
        tr
            ? 'Toplamlar son 2 kayıtlı sefere aittir.'
            : 'Totals cover the last 2 saved runs.',
      );
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('endless-continue')),
            )
            .onPressed,
        isNull,
      );
      await _tap(t, 'endless-new');
      expect(starts, 1);
      await t.ensureVisible(find.byKey(const ValueKey('endless-settings')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('ART-12 empty owner and actual progression navigation', (
    t,
  ) async {
    _viewport(t, const Size(393, 852));
    final AppSession app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await t.pumpWidget(
      AppScope(
        session: app,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            '/settings': (_) => const Scaffold(
              body: SizedBox(key: ValueKey('art12-settings-route')),
            ),
          },
          home: const EndlessEntryScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(_value(t, 'endless-personal-best'), '—');
    expect(_value(t, 'endless-total-ships'), '0');
    expect(_value(t, 'endless-total-cargo'), '0');
    await _tap(t, 'endless-settings');
    final settings = find.byKey(const ValueKey('art12-settings-route'));
    expect(settings, findsOneWidget);
    Navigator.of(t.element(settings)).pop();
    await t.pumpAndSettle();
    await _tap(t, 'endless-achievements');
    expect(
      find.byKey(const ValueKey('art21-23-tab-achievements')),
      findsOneWidget,
    );
    final title = find.byKey(const ValueKey('art21-23-title'));
    expect(title, findsOneWidget);
    await _tap(t, 'art21-23-tab-missions');
    expect(
      find.byKey(const ValueKey('art21-23-scroll-missions')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
