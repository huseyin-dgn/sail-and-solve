// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/prototype/gameplay_viewport_policy.dart';
import 'package:mobile/presentation/prototype/step01_information_depot.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('long port heading fits $size text $scale', (t) async {
        final compact = GameplayViewportPolicy(
          MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        ).compact;
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final names = [
          for (final region in journeyRegions)
            for (final location in region.locations) ...[
              location.name.tr,
              location.name.en,
            ],
        ]..sort((a, b) => b.length.compareTo(a.length));
        for (final name in names.take(3)) {
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(fontFamily: 'Roboto'),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topCenter,
                    child: GameplayHeaderAD(
                      compact: compact,
                      title: Text(
                        name,
                        key: const ValueKey('port-name'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      badge: 'Bölüm 125',
                      information: IconButton(
                        key: const ValueKey('info'),
                        onPressed: () {},
                        icon: const Icon(Icons.info),
                      ),
                      actions: [
                        IconButton(
                          key: const ValueKey('pause'),
                          onPressed: () {},
                          icon: const Icon(Icons.pause),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          Rect rect(String key) => t.getRect(find.byKey(ValueKey(key)));
          final heading = rect('gameplay-port-heading');
          final badge = rect('gameplay-level-badge-pill');
          final title = rect('port-name');
          expect(heading.inflate(.1).contains(badge.topLeft), isTrue);
          expect(heading.inflate(.1).contains(badge.bottomRight), isTrue);
          expect(heading.inflate(.1).contains(title.topLeft), isTrue);
          expect(heading.inflate(.1).contains(title.bottomRight), isTrue);
          expect(badge.overlaps(title), isFalse);
          expect(badge.overlaps(rect('pause')), isFalse);
          if (compact) {
            expect(rect('info').right, lessThanOrEqualTo(heading.left + .1));
          } else {
            expect(rect('info').bottom, lessThanOrEqualTo(heading.top + .1));
          }
          for (final key in ['info', 'pause']) {
            expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
            expect(rect(key).width, greaterThanOrEqualTo(44));
            expect(rect(key).height, greaterThanOrEqualTo(44));
          }
          expect(t.takeException(), isNull, reason: name);
        }
      });
    }
  }
}
