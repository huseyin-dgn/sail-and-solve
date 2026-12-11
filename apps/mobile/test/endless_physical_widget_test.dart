// SDK compatibility export, consistent with the existing widget tests.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';

import 'endless_widget_test.dart' as ui;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

/// Read-only selection of a real, unambiguous cross-area holding move.
/// Neither the engine nor the selection controller is used to execute a move.
/// The test must exercise the actual production widget controls.
(EntityId, EntityId)? _holdingMove(HarborSession session) {
  final state = session.state;
  final cargo = state.transfer.allCargo.toList();
  // Prefer the ordinary blue blocker in the initial advanced wave, when present.
  // Keep the selection based on actual legal destinations rather than fixed IDs.
  cargo.sort((a, b) {
    final aPriority = a.id.value.endsWith('/cross-blue') ? 0 : 1;
    final bPriority = b.id.value.endsWith('/cross-blue') ? 0 : 1;
    final byPriority = aPriority.compareTo(bPriority);
    return byPriority == 0 ? a.id.value.compareTo(b.id.value) : byPriority;
  });
  for (final item in cargo) {
    final location = state.transfer.locate(item.id);
    if (location == null ||
        !location.isAccessible ||
        location.address.kind != CargoLocationKind.activeWagon ||
        session.configuration.linkedCargo?.groupFor(item.id) != null) {
      continue;
    }
    final selection = HarborSession.queries.selectCargo(
      state,
      item.id,
      areaId: session.interactionAreaId,
    );
    for (final target in selection.areaTargets) {
      if (target.destination.kind != CargoDestinationKind.areaTransfer ||
          target.destination.directShipId != null) {
        continue;
      }
      // The production transfer button performs the move immediately only
      // when there is one legal destination for this transfer point.
      if (selection.areaTargets
              .where((other) => other.pointId == target.pointId)
              .length ==
          1) {
        return (item.id, target.pointId);
      }
    }
  }
  return null;
}

HarborSession _session(WidgetTester t) =>
    t.widget<DenseHarborScreen>(find.byType(DenseHarborScreen)).session!;

void main() {
  for (final usePicker in [false, true]) {
    testWidgets('Physical Endless area transfer, pause, resume and settlement '
        '(${usePicker ? 'accessible picker' : 'arena tap'})', (t) async {
      t.view.physicalSize = usePicker
          ? const Size(430, 932)
          : const Size(393, 852);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      await ui.mount(t, app);
      await ui.tap(t, 'endless-new');
      expect(find.byType(DenseHarborScreen), findsOneWidget);
      final s = _session(t);
      expect(s.state.mode, GameMode.endless);
      expect(s.state.transfer.yard.physicalIndex, isNotNull);
      expect(s.state.transfer.fleet.loadingPoints, hasLength(3));
      expect(s.view.consequence.enabled, isTrue);
      expect(s.canInteract, isTrue);
      final choice = _holdingMove(s);
      expect(choice, isNotNull, reason: 'Expected a legal initial area move');
      final (cargoId, pointId) = choice!;
      final before = s.state.movesUsed;
      final beforeAddress = s.state.transfer.locate(cargoId)!.address;
      final configurationId = s.configuration.endless!.id;
      final sessionId = s.state.sessionId;

      if (usePicker) {
        await ui.tap(t, 'cargo-picker');
        await ui.tap(t, 'pick-${cargoId.value}');
      } else {
        final cargo = find.byKey(ValueKey('arena-${cargoId.value}'));
        expect(cargo.hitTestable(), findsOneWidget);
        await ui.tap(t, 'arena-${cargoId.value}');
      }
      // Selection alone is not a transfer. The area control is the action.
      expect(s.state.movesUsed, before);
      expect(s.state.transfer.locate(cargoId)!.address, beforeAddress);
      await ui.tap(t, 'consequence-transfer-${pointId.value}');
      expect(s.state.movesUsed, before + 1);
      expect(
        s.state.transfer.locate(cargoId)!.address.kind,
        CargoLocationKind.transferPoint,
      );
      expect(s.state.transfer.locate(cargoId)!.address.ownerId, pointId);
      final shipped = EndlessStatistics(s.state).physicalShipped;
      final ships = EndlessStatistics(s.state).departedShips;
      final waves = EndlessStatistics(s.state).completedWaves;
      final previousResults = app.playerProgression.recent.length;

      await ui.tap(t, 'dense-pause');
      expect(s.state.status, GameSessionStatus.paused);
      await ui.tap(t, 'dense-menu');
      await ui.tap(t, 'endless-save-exit');
      expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
      expect(store.value, isNotNull);
      await ui.tap(t, 'endless-continue');
      final resumed = _session(t);
      expect(resumed.state.sessionId, isNot(sessionId));
      expect(resumed.configuration.endless!.id, configurationId);
      expect(resumed.state.status, GameSessionStatus.paused);
      expect(resumed.state.movesUsed, before + 1);
      expect(
        resumed.state.transfer.locate(cargoId)!.address.kind,
        CargoLocationKind.transferPoint,
      );
      expect(resumed.state.transfer.locate(cargoId)!.address.ownerId, pointId);
      await ui.tap(t, 'dense-resume');
      expect(resumed.state.status, GameSessionStatus.active);
      await ui.tap(t, 'dense-pause');
      expect(find.byKey(const ValueKey('endless-end')), findsNothing);
      await ui.tap(t, 'dense-menu');
      await ui.tap(t, 'endless-end');
      expect(resumed.state.runtime.ended, isTrue);
      expect(
        find.byKey(const ValueKey('endless-final-statistics')),
        findsOneWidget,
      );
      final progression = app.playerProgression;
      expect(progression.recent.length, previousResults + 1);
      final result = progression.recent.first;
      expect(result.reason, EndlessEndReason.playerEnded);
      expect(result.metrics[PlayerMetric.moves], before + 1);
      expect(result.metrics[PlayerMetric.physicalCargo], shipped);
      expect(result.metrics[PlayerMetric.ships], ships);
      expect(result.metrics[PlayerMetric.waves], waves);
      expect(
        result.score,
        app.progressionPolicy.score.calculate(result.metrics),
      );
      expect(progression.processedResults, contains(result.id));
      await ui.tap(t, 'endless-result-close');
      expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
      expect(app.playerProgression.recent.length, previousResults + 1);
      expect(app.playerProgression.wallet.balance, progression.wallet.balance);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }, skip: !PhysicalContentRouting.candidateEnabledByBuild);
  }
}
