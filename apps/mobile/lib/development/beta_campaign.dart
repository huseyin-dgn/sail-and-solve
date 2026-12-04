import 'package:game_content/beta_pack.dart';
import 'package:game_content/content_pack.dart';
import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';
import 'generated_arena_level.dart';

abstract final class BetaCampaign {
  static final ContentPack pack = loadBetaPack();
  static final JourneyCampaign catalog = pack.campaign();
  static DenseArenaLevel level(EntityId id) => verifiedGeneratedArena(
    pack.entries.firstWhere((e) => e.level.configuration.id == id).level,
  );
}
