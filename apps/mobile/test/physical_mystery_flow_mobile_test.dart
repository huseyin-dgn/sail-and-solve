// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_development_content.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';
import 'package:mobile/presentation/prototype/quayside_cargo_art.dart';

void main() {
  testWidgets(
    'mystery token does not expose color until committed blockers leave',
    (tester) async {
      final level = PhysicalDevelopmentContent.mysteryFlow();
      final session = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(session.dispose);
      final drag = HarborDragController(session);
      addTearDown(drag.dispose);
      // Inspect the actual canvas; the occluded lower cargo must not have a
      // tap target or semantics node, rather than only being painted behind blue.
      final world = GlobalKey();
      Future<void> render() => tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: DenseArenaCanvas(
                session: session,
                layout: level.layout,
                drag: drag,
                worldKey: world,
                onCargo: (_) {},
                onInvalid: () {},
                progress: 1,
              ),
            ),
          ),
        ),
      );
      final mystery = EntityId('physical-mystery-flow-v2/cargo-0-0');
      Finder token(EntityId id) => find.byKey(ValueKey('arena-${id.value}'));
      Future<void> send(int index) async {
        final selected = session.select(
          EntityId('physical-mystery-flow-v2/cargo-0-$index'),
        )!;
        final result = session.move(
          selected,
          CargoDestination.ship(selected.options.targets.single.shipId),
        );
        expect(result?.isApplied, isTrue);
        final transition = session.transition;
        if (transition != null) session.finishAnimation(transition.serial);
        await render();
      }

      await render();
      expect(token(mystery), findsNothing);
      await send(1);
      expect(token(mystery), findsOneWidget);
      final masked = tester.widget<PhysicalCargoToken>(
        find.ancestor(
          of: token(mystery),
          matching: find.byType(PhysicalCargoToken),
        ),
      );
      expect(masked.colorMasked, isTrue);
      expect(find.text('?'), findsOneWidget);
      expect(
        find.descendant(
          of: token(mystery),
          matching: find.byIcon(Icons.lock_rounded),
        ),
        findsOneWidget,
      );
      final maskedArt = tester.widget<ToyCargoSprite>(
        find.descendant(
          of: token(mystery),
          matching: find.byType(ToyCargoSprite),
        ),
      );
      expect(maskedArt.color, const Color(0xFF7B8792));
      expect(session.select(mystery)?.options.targets ?? [], isEmpty);
      await send(2);
      final revealed = tester.widget<PhysicalCargoToken>(
        find.ancestor(
          of: token(mystery),
          matching: find.byType(PhysicalCargoToken),
        ),
      );
      expect(revealed.colorMasked, isFalse);
      expect(session.select(mystery)!.options.targets, isNotEmpty);
    },
  );
}
