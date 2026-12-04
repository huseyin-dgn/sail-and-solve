// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/store_screen.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  for (final language in ['en', 'tr'])
    testWidgets(
      'store localized/offline provider disabled and actual insufficient Core purchase in $language',
      (t) async {
        final app = await proof.owner(TestStore()),
            controller = EndlessController(
              app: app,
              configuration: EndlessDevelopment.configuration(
                assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
              ),
              sessionId: EntityId('store-widget'),
              autoTick: false,
            );
        addTearDown(controller.dispose);
        addTearDown(app.dispose);
        await t.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: StoreScreen(endless: controller),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('store-personal-balance')),
          findsOneWidget,
        );
        expect(
          t
              .widget<FilledButton>(
                find.byKey(const ValueKey('store-server-purchase')),
              )
              .onPressed,
          isNull,
        );
        await t.ensureVisible(
          find.byKey(const ValueKey('store-personal-hint')),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('store-personal-hint')));
        await t.pumpAndSettle();
        final confirm = find.widgetWithText(
          FilledButton,
          language == 'tr' ? 'Tamam' : 'OK',
        );
        await t.tap(confirm);
        await t.pumpAndSettle();
        expect(app.playerProgression.wallet.balance, 0);
        expect(controller.harbor.state.runtime.paidHints, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
}
