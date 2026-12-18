import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dart runner starts without product imports', () {
    expect(2 + 2, 4);
  });
  testWidgets('Flutter engine starts without product imports', (t) async {
    await t.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text('Engine probe'),
      ),
    );
    expect(find.text('Engine probe'), findsOneWidget);
  });
}
