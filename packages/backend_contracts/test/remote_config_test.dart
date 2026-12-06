import 'package:backend_contracts/remote_config.dart';
import 'package:test/test.dart';

void main() {
  test('strict config defaults, advisory build and deny unknown flags', () {
    final c = RemoteConfig.fromJson({
      'revision': 1,
      'config': RemoteConfig.defaultValues,
    });
    expect(c.dailyCount, 3);
    expect(c.betaVisible, 39);
    expect(c.remoteContent, isTrue);
    expect(c.allows('ranked'), isTrue);
    expect(c.allows('providerActivation'), isFalse);
    expect(RemoteConfig.bundled.revision, 0);
    final paused = RemoteConfig.fromJson({
      'revision': 2,
      'config': {...c.values, 'maintenance': true},
    });
    for (final f in ['ranked', 'store', 'social', 'push'])
      expect(paused.allows(f), isFalse);
  });
  test(
    'unknown, null, out of bounds, malformed and control fields fail closed',
    () {
      for (final bad in <Map<String, Object?>>[
        {...RemoteConfig.defaultValues, 'price': 0},
        {...RemoteConfig.defaultValues, 'maintenance': 1},
        {...RemoteConfig.defaultValues, 'dailyCount': 13},
        {...RemoteConfig.defaultValues, 'betaVisible': -1},
        {...RemoteConfig.defaultValues, 'minimumBuild': 0},
        {...RemoteConfig.defaultValues, 'announcementTr': 'a\n'},
        {
          ...RemoteConfig.defaultValues,
          'announcementEn': List.filled(241, 'x').join(),
        },
        {...RemoteConfig.defaultValues, 'remoteContent': null},
      ]) {
        expect(
          () => RemoteConfig.fromJson({'revision': 1, 'config': bad}),
          throwsFormatException,
        );
      }
      expect(
        () => RemoteConfig.fromJson({
          'revision': 0,
          'config': RemoteConfig.defaultValues,
        }),
        throwsFormatException,
      );
      expect(
        () => RemoteConfig.fromJson({
          'revision': 513,
          'config': RemoteConfig.defaultValues,
        }),
        throwsFormatException,
      );
      expect(
        () => RemoteConfig.fromJson({
          'revision': 1,
          'config': RemoteConfig.defaultValues,
          'token': 'x',
        }),
        throwsFormatException,
      );
    },
  );
}
