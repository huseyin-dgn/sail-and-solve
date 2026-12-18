import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/phone_orientation_policy.dart';

void main() {
  testWidgets('web on an Android browser never locks orientation', (t) async {
    expect(kIsWeb, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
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
    policy.didChangeMetrics();
    await t.pump();
    expect(requests, isEmpty);
  });
}
