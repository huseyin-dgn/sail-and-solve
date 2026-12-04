import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test(
    'CLI generates, verifies, rejects damaged proof and handles invalid input',
    () async {
      final dir = Directory.systemTemp.createTempSync('sail-level-tools-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final output = '${dir.path}/generated.json';
      Future<ProcessResult> run(List<String> args) => Process.run(
        Platform.resolvedExecutable,
        ['run', 'bin/level_tools.dart', ...args],
      );
      final generate = await run([
        'generate',
        '--seed',
        '3',
        '--cargo',
        '4',
        '--out',
        output,
      ]);
      expect(generate.exitCode, 0, reason: '${generate.stderr}');
      final data = jsonDecode(File(output).readAsStringSync()) as Map;
      expect(data['status'], 'verified');
      final verify = await run(['verify', '--config', output]);
      expect(verify.exitCode, 0, reason: '${verify.stderr}');
      expect(jsonDecode(verify.stdout as String)['verified'], isTrue);
      data['level']['certificate']['steps'][0]['after'] = 'corrupt';
      File(output).writeAsStringSync(jsonEncode(data));
      expect((await run(['verify', '--config', output])).exitCode, 1);
      expect((await run(['generate', '--cargo', '-1'])).exitCode, 2);
    File(output).writeAsStringSync(jsonEncode({'cargo':4,'unknownPolicy':true}));
    expect((await run(['generate','--config',output])).exitCode,2);
    },
  );
}
