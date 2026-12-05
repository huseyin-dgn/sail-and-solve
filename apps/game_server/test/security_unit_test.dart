import 'dart:async';
import 'dart:convert';

import 'package:game_server/bounded_io.dart';
import 'package:game_server/security_events.dart';
import 'package:test/test.dart';

void main() {
  test('total stream deadline cancels a slow trickle and byte ceiling stops accumulation', () async {
    var canceled = false;
    final stream = StreamController<List<int>>(
      onCancel: () {
        canceled = true;
      },
    );
    final timer = Timer.periodic(
      const Duration(milliseconds: 2),
      (_) => stream.add([1]),
    );
    try {
      await expectLater(
        readBoundedBytes(
          stream.stream,
          limit: 1000,
          timeout: const Duration(milliseconds: 30),
        ),
        throwsA(isA<TimeoutException>()),
      );
      expect(canceled, true);
    } finally {
      timer.cancel();
      await stream.close();
    }
    await expectLater(
      readBoundedBytes(
        Stream.value(List.filled(101, 0)),
        limit: 100,
        timeout: const Duration(seconds: 1),
      ),
      throwsFormatException,
    );
  });
  test('security events are bounded and never include arbitrary payload/code/correlation', () {
    final lines = <String>[],
        events = SecurityEvents(write: lines.add, limit: 3);
    for (var i = 0; i < 20; i++) {
      events.emit('password=secret token=unsafe', 'email@example.test');
    }
    expect(lines.length, 3);
    for (final line in lines) {
      expect(jsonDecode(line), {
        'event': 'security',
        'code': 'rejected',
        'correlation': 'redacted',
      });
    }
  });
  test(
    'local admission limits a credential without denying a different one',
    () {
      final admission = LocalAdmission();
      expect(admission.allow('first', limit: 1), true);
      expect(admission.allow('first', limit: 1), false);
      expect(admission.allow('second', limit: 1), true);
      for (var i = 0; i < 1000; i++) {
        expect(admission.allow('key-$i'), true);
      }
    },
  );
}
