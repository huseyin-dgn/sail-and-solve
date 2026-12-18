import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iPhone portrait, iPad supported orientations retained', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    List<String> orientations(String key) =>
        RegExp(r'<string>([^<]+)</string>')
            .allMatches(
              RegExp(
                '<key>$key</key>\\s*<array>(.*?)</array>',
                dotAll: true,
              ).firstMatch(plist)!.group(1)!,
            )
            .map((m) => m.group(1)!)
            .toList();
    expect(orientations('UISupportedInterfaceOrientations'), [
      'UIInterfaceOrientationPortrait',
    ]);
    expect(orientations('UISupportedInterfaceOrientations~ipad'), [
      'UIInterfaceOrientationPortrait',
      'UIInterfaceOrientationPortraitUpsideDown',
      'UIInterfaceOrientationLandscapeLeft',
      'UIInterfaceOrientationLandscapeRight',
    ]);
  });
  test(
    'Android startup uses real display policy without a global tablet lock',
    () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final activity = File(
        'android/app/src/main/kotlin/com/example/mobile/MainActivity.kt',
      ).readAsStringSync();
      expect(manifest, isNot(contains('android:screenOrientation="portrait"')));
      expect(activity, contains('getRealMetrics(metrics)'));
      expect(activity, contains('shortestDp < 600'));
      expect(activity, contains('ActivityInfo.SCREEN_ORIENTATION_PORTRAIT'));
      expect(activity, contains('ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED'));
      for (final callback in [
        'onCreate',
        'onResume',
        'onConfigurationChanged',
      ]) {
        expect(
          RegExp(
            'override fun $callback\\([^)]*\\) \\{([^}]+)',
            dotAll: true,
          ).firstMatch(activity)!.group(1),
          contains('applyPhoneOrientation()'),
        );
      }
    },
  );
  test('Flutter awaits phone policy before runApp and splash', () {
    final source = File('lib/main.dart').readAsStringSync();
    expect(
      source.indexOf('await PhoneOrientationPolicy(binding).initialize()'),
      lessThan(source.indexOf('runApp(')),
    );
    expect(source, contains('WidgetsFlutterBinding.ensureInitialized()'));
  });
}
