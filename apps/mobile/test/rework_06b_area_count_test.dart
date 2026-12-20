// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/quay_practice_game.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/consequence_widgets.dart';

import 'journey_progress_test.dart' as proof;

void main() {
  testWidgets(
    'A/B counts follow authoritative yard, bridge and shipped locations',
    (t) async {
      final s = HarborSession(
        configuration: QuayPracticeGame(QuayLesson.transfer)
            .state
            .configuration,
        clock: proof.FakeClock(),
        autoTick: false,
      );
      addTearDown(s.dispose);
      final drag = HarborDragController(s);
      addTearDown(drag.dispose);
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 76,
                child: ListenableBuilder(
                  listenable: s,
                  builder: (c, _) => ConsequenceControls(
                    session: s,
                    drag: drag,
                    onArea: s.setInteractionArea,
                    onDrop: (_, _) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('A · 1'), findsOneWidget);
      expect(find.text('B · 0'), findsOneWidget);
      s.setInteractionArea(QuayPracticeGame.id('A'));
      final selected = s.select(QuayPracticeGame.id('transfer'))!;
      proof.apply(
        s,
        s.move(
          selected,
          CargoDestination.areaTransfer(
            pointId: QuayPracticeGame.id('bridge'),
            targetAreaId: QuayPracticeGame.id('B'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('A · 0'), findsOneWidget);
      expect(find.text('B · 1'), findsOneWidget);
      s.setInteractionArea(QuayPracticeGame.id('B'));
      proof.apply(
        s,
        s.move(
          s.select(QuayPracticeGame.id('transfer'))!,
          CargoDestination.ship(QuayPracticeGame.id('first')),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('B · 0'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
