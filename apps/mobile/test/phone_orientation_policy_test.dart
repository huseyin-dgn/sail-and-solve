import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/phone_orientation_policy.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform locks phones before first frame and after resume', (
      t,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.display.size = const Size(1179, 2556);
      t.view.display.devicePixelRatio = 3;
      addTearDown(t.view.display.reset);
      final requests = <List<dynamic>>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations')
            requests.add(call.arguments as List<dynamic>);
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final policy = PhoneOrientationPolicy(t.binding);
      addTearDown(policy.dispose);
      await policy.initialize();
      expect(requests, [
        ['DeviceOrientation.portraitUp'],
      ]);
      // Rotating the physical display must not unlock a phone.
      t.view.display.size = const Size(2556, 1179);
      policy.didChangeMetrics();
      await t.pump();
      expect(requests, hasLength(1));
      policy.didChangeAppLifecycleState(AppLifecycleState.paused);
      policy.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await t.pump();
      expect(requests.last, ['DeviceOrientation.portraitUp']);
      expect(requests, hasLength(2));
      // An opened foldable/tablet releases the phone lock. Its narrow window
      // must not be mistaken for a phone or a letterboxed phone display.
      t.view.physicalSize = const Size(375, 667);
      addTearDown(t.view.resetPhysicalSize);
      t.view.display.size = const Size(2400, 3200);
      policy.didChangeMetrics();
      await t.pump();
      expect(requests.last, isEmpty);
      t.view.display.size = const Size(1179, 2556);
      policy.didChangeMetrics();
      await t.pump();
      expect(requests.last, ['DeviceOrientation.portraitUp']);
    });
    testWidgets('$platform tablet retains OS orientations', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.display.size = const Size(1536, 2048);
      t.view.display.devicePixelRatio = 2;
      addTearDown(t.view.display.reset);
      final requests = <Object?>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations')
            requests.add(call.arguments);
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final policy = PhoneOrientationPolicy(t.binding);
      addTearDown(policy.dispose);
      await policy.initialize();
      expect(requests, [<String>[]]);
    });
  }
  testWidgets('desktop startup does not request an orientation', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final requests = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        requests.add(call);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final policy = PhoneOrientationPolicy(t.binding);
    addTearDown(policy.dispose);
    await policy.initialize();
    expect(requests, isEmpty);
  });
}
