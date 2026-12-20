import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/main.dart';

import 'test_store.dart';

void main() {
  testWidgets('Application starts successfully', (tester) async {
    await tester.pumpWidget(SailAndSolveApp(store: TestStore()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('intro-next')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('Mobile application can access Game Core', () {
    expect(gameCorePackageName, 'game_core');
  });
}
