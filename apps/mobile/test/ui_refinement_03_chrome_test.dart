// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'support/refinement_03_journey.dart';

void main() {
  testWidgets(
    'Production UI before final stranding explains transformation and executes storage',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final scenario = journeyTwo(crossings: 1);
      final s = scenario.session;
      addTearDown(s.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DenseHarborScreen(session: s, level: scenario.level),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('open-transformation')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transform-unavailable')),
        findsOneWidget,
      );
      final before = s.state;
      await t.tap(find.byKey(const ValueKey('transform-cancel')));
      await t.pumpAndSettle();
      expect(s.state, same(before));
      final held = s.view.consequence.heldCargo.first.cargo.id;
      await t.tap(find.byKey(ValueKey('arena-${held.value}')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('dense-storage')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('confirm-storage')));
      await t.pumpAndSettle();
      expect(s.view.storage.usedCapacity, 1);
      expect(s.state.transfer.locate(held)!.kind, CargoLocationKind.storage);
      expect(s.view.consequence.heldCargo, isEmpty);
      expect(s.outcome.isTerminal, isFalse);
      expect(s.busy, isFalse);
      expect(t.takeException(), isNull);
    },
  );
}
