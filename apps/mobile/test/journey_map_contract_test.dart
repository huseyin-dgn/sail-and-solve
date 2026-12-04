// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/screens/island_journey_route.dart';
import 'package:mobile/presentation/screens/mode_screens.dart';

void main() {
  testWidgets(
    'Journey states map to yellow, red and gray without granting access',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: IslandJourneyRoute(
            subtitle: 'Journey',
            levels: [
              ChapterSummary(
                id: 'done',
                title: 'Completed',
                description: '',
                completed: true,
                onStart: () {},
              ),
              ChapterSummary(
                id: 'open',
                title: 'Playable',
                description: '',
                onStart: () {},
              ),
              const ChapterSummary(
                id: 'locked',
                title: 'Locked',
                description: '',
              ),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      FilledButton node(String id) => t.widget<FilledButton>(
        find.descendant(
          of: find.byKey(ValueKey(id)),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        node('done').style!.backgroundColor!.resolve({}),
        const Color(0xFFF0C34E),
      );
      expect(
        node('open').style!.backgroundColor!.resolve({}),
        const Color(0xFFD6534F),
      );
      expect(
        node('locked').style!.backgroundColor!.resolve({WidgetState.disabled}),
        const Color(0xFF8A9198),
      );
      expect(node('locked').onPressed, isNull);
      expect(
        node('open').style!.fixedSize!.resolve({})!.width,
        inInclusiveRange(36, 42),
      );
      expect(t.getSize(find.byKey(const ValueKey('open'))).width, 48);
    },
  );
  testWidgets('future levels use the same paged map and retain locks', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: IslandJourneyRoute(
          subtitle: 'Journey',
          levels: List.generate(
            17,
            (i) => ChapterSummary(
              id: 'level-$i',
              title: 'Level ${i + 1}',
              description: '',
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('level-0')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('island-page-next')));
    await t.tap(find.byKey(const ValueKey('island-page-next')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('level-8')), findsOneWidget);
    expect(find.byKey(const ValueKey('level-0')), findsNothing);
    await t.tap(find.byKey(const ValueKey('island-page-next')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('level-16')), findsOneWidget);
    final last = t.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const ValueKey('level-16')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(last.onPressed, isNull);
  });
}
