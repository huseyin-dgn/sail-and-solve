import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'journey_test.dart' as j;

void main() {
  test('read-only map derives completion, playability and pages beyond eight levels', () {
    final c = j.campaign(
      levels: [
        j.level('one', 0),
        for (var i = 1; i < 12; i++)
          j.level('level-$i', i, after: i == 1 ? 'one' : 'level-${i - 1}'),
      ],
    );
    final empty = j.empty(c);
    final first = JourneyMapSnapshot(c, empty, pageSize: 3);
    expect(first.nodes, hasLength(12));
    expect(first.nodes.last.page, 3);
    expect(first.nodes.last.position, 2);
    expect(first.nextPlayable!.id, f.id('one'));
    expect(first.nodes.first.status, JourneyMapStatus.playable);
    expect(
      first.nodes.skip(1).every((n) => n.status == JourneyMapStatus.locked),
      isTrue,
    );
    expect(() => first.nodes.clear(), throwsUnsupportedError);
    final attempt = c.begin(empty, f.id('one'), f.id('attempt'));
    final progress = empty.record(c, attempt.finish(j.win(attempt)));
    final updated = JourneyMapSnapshot(c, progress);
    expect(updated.nodes.first.status, JourneyMapStatus.completed);
    expect(updated.nodes[1].status, JourneyMapStatus.playable);
    expect(updated.nextPlayable!.id, f.id('level-1'));
    expect(first.nodes.first.status, JourneyMapStatus.playable);
    expect(
      () => JourneyMapSnapshot(c, empty, pageSize: 0),
      throwsArgumentError,
    );
  });
}
