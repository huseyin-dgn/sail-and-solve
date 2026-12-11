// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

const _navy = Color(0xFF123C55);
const _gold = Color(0xFFE7B75C);
const _paper = Color(0xFFFFEED0);

IconData tutorialTopicIcon(TutorialTopic topic) => switch (topic) {
  TutorialTopic.introduction => Icons.touch_app_rounded,
  TutorialTopic.futureMove => Icons.schedule_rounded,
  TutorialTopic.consequence => Icons.swap_horiz_rounded,
  TutorialTopic.linkedCargo => Icons.link_rounded,
  TutorialTopic.cargoBalance => Icons.balance_rounded,
  TutorialTopic.cargoTransformation => Icons.transform_rounded,
};

/// Static instructional art, not a second game board. No commands, timers,
/// rewards or tutorial state are produced by the illustration.
class TutorialStepArt extends StatelessWidget {
  const TutorialStepArt({required this.topic, required this.step, super.key});
  final TutorialTopic topic;
  final int step;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: AspectRatio(
            aspectRatio: 1.8,
            child: ExcludeSemantics(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/art/voyage_panorama.webp',
                    fit: BoxFit.cover,
                    cacheWidth: 540,
                    filterQuality: FilterQuality.low,
                    errorBuilder: (_, _, _) => const ColoredBox(color: _navy),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x10224561), Color(0xD011425C)],
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, box) {
                      final w = box.maxWidth, h = box.maxHeight;
                      // Positions scale with the available illustration width,
                      // never with the text scale or the gameplay camera.
                      Widget sprite(
                        String asset,
                        double x,
                        double y,
                        double width,
                        double height,
                      ) => Positioned(
                        left: w * x,
                        top: h * y,
                        width: w * width,
                        height: h * height,
                        child: Image.asset(
                          'assets/art/$asset.webp',
                          fit: BoxFit.contain,
                          cacheWidth: 180,
                          filterQuality: FilterQuality.low,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.inventory_2_rounded,
                            color: _gold,
                          ),
                        ),
                      );
                      Widget emblem(
                        IconData icon,
                        double x,
                        double y, {
                        double factor = .22,
                      }) {
                        final size = w * factor;
                        return Positioned(
                          left: w * x,
                          top: h * y,
                          width: size,
                          height: size,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF286E8C), _navy],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(color: _gold, width: 2),
                            ),
                            child: Icon(icon, size: size * .58, color: _paper),
                          ),
                        );
                      }

                      final intro = topic == TutorialTopic.introduction;
                      final helpers = intro && step == 2;
                      final balance = topic == TutorialTopic.cargoBalance;
                      final linked = topic == TutorialTopic.linkedCargo;
                      final future = topic == TutorialTopic.futureMove;
                      final transform =
                          topic == TutorialTopic.cargoTransformation;
                      return Stack(
                        children: [
                          if (helpers) ...[
                            emblem(Icons.lightbulb_rounded, .10, .29),
                            emblem(Icons.undo_rounded, .39, .29),
                            emblem(Icons.timer_rounded, .68, .29),
                          ] else if (balance) ...[
                            sprite('game_boat_blue', .20, .22, .60, .70),
                            emblem(
                              Icons.balance_rounded,
                              .40,
                              .06,
                              factor: .20,
                            ),
                            if (step == 1) ...[
                              sprite(
                                'game_cargo_gold_small',
                                .15,
                                .34,
                                .22,
                                .40,
                              ),
                              sprite(
                                'game_cargo_teal_small',
                                .64,
                                .34,
                                .22,
                                .40,
                              ),
                            ],
                          ] else ...[
                            sprite('game_cargo_gold_small', .06, .31, .28, .56),
                            if (linked)
                              sprite(
                                'game_cargo_teal_small',
                                .21,
                                .38,
                                .28,
                                .52,
                              ),
                            if (transform)
                              sprite('game_cargo_gold_long', .64, .30, .30, .60)
                            else if (topic == TutorialTopic.consequence)
                              sprite('game_depot', .63, .22, .31, .67)
                            else
                              sprite('game_boat_gold', .58, .24, .40, .69),
                            emblem(
                              intro && step == 0
                                  ? Icons.touch_app_rounded
                                  : linked
                                  ? Icons.link_rounded
                                  : future && step == 0
                                  ? Icons.schedule_rounded
                                  : transform
                                  ? Icons.transform_rounded
                                  : Icons.arrow_forward_rounded,
                              .40,
                              .32,
                              factor: .20,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class TutorialStepProgress extends StatelessWidget {
  const TutorialStepProgress({
    required this.step,
    required this.count,
    required this.completed,
    super.key,
  });
  final int step, count;
  final bool completed;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < count; i++)
        Expanded(
          child: Container(
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: completed || i < step
                  ? const Color(0xFF23834B)
                  : i == step
                  ? _gold
                  : const Color(0xFFCFBEA4),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
    ],
  );
}
