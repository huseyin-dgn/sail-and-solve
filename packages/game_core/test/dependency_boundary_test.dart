import 'dart:io';

import 'package:test/test.dart';

void main() {
  test(
    'Game Core runtime stays pure Dart without Flutter, Flame or platform APIs',
    () {
      final manifest = File('pubspec.yaml').readAsStringSync();
      expect(
        manifest,
        isNot(matches(RegExp(r'^dependencies:', multiLine: true))),
      );
      final forbidden = [
        'package:flutter/',
        'package:flame/',
        'dart:io',
        'dart:html',
        'dart:ui',
        'dart:ffi',
        'dart:js_interop',
      ];
      final directives = RegExp(r'''(?:import|export)\s+['"]([^'"]+)['"]''');
      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final source = file.readAsStringSync();
        for (final match in directives.allMatches(source)) {
          for (final prefix in forbidden) {
            expect(
              match.group(1),
              isNot(startsWith(prefix)),
              reason: file.path,
            );
          }
        }
      }
    },
  );
}
