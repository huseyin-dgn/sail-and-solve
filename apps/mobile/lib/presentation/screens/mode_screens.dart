// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import '../prototype/development_level_entry.dart';
import '../prototype/prototype_l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/components.dart';
import '../widgets/landing_scene.dart';
import '../widgets/local_actions.dart';
import '../widgets/voyage_page.dart';

class ModeDetailScreen extends StatelessWidget {
  const ModeDetailScreen({required this.journey, super.key});
  final bool journey;
  @override
  Widget build(BuildContext context) => VoyagePage(
    background: journey
        ? 'assets/art/journey_full_scene.webp'
        : 'assets/art/voyage_full_scene.webp',
    heroSpace: 34,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VoyageTitle(
          journey ? 'Journey' : 'Endless',
          subtitle: journey
              ? context.l10n.journeyDescription
              : context.l10n.endlessDescription,
        ),
        VoyagePanel(
          emblem: journey ? Icons.explore_rounded : Icons.all_inclusive_rounded,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: ExcludeSemantics(
                  child: Image.asset(
                    journey
                        ? 'assets/art/voyage_panorama.webp'
                        : 'assets/art/endless_ship.webp',
                    width: double.infinity,
                    height: 155,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                journey
                    ? context.l10n.journeyDetail
                    : context.l10n.endlessDetail,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: journey
                    ? context.l10n.selectChapters
                    : context.l10n.startGame,
                icon: journey ? Icons.map_outlined : Icons.play_arrow_rounded,
                onPressed: journey
                    ? () => Navigator.pushNamed(context, '/chapters')
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LandingNote(
          journey
              ? PrototypeL10n(context).t('journeyDescription')
              : context.l10n.gameUnavailable,
        ),
        const SizedBox(height: 14),
        SecondaryButton(
          label: context.l10n.returnModes,
          onPressed: () => returnToModes(context),
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: context.l10n.returnMenu,
          onPressed: () => returnToMenu(context),
        ),
      ],
    ),
  );
}

/// Presentation metadata only; no progression, difficulty or gameplay data.
class ChapterSummary {
  const ChapterSummary({
    required this.id,
    required this.title,
    required this.description,
    this.onStart,
    this.actionLabel,
  });
  final String id;
  final String title;
  final String description;
  final VoidCallback? onStart;
  final String? actionLabel;
}

class ChapterSelectionScreen extends StatelessWidget {
  const ChapterSelectionScreen({
    this.chapters = const [],
    this.overview,
    this.footer,
    this.subtitle,
    super.key,
  });
  final List<ChapterSummary> chapters;
  final Widget? overview, footer;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => VoyagePage(
    background: 'assets/art/journey_full_scene.webp',
    heroSpace: 18,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VoyagePanel(
          padding: 12,
          child: Column(
            children: [
              Text(
                context.l10n.chapterSelection,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                subtitle ?? context.l10n.chapterSubtitle,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (overview != null) overview!,
        const SizedBox(height: 22),
        if (chapters.isEmpty)
          VoyagePanel(
            emblem: Icons.anchor_rounded,
            child: Column(
              children: [
                Text(
                  context.l10n.noChaptersTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Text(
                  context.l10n.noChaptersMessage,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, bounds) {
              final stagger =
                  bounds.maxWidth >= 310 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 20;
              return Column(
                children: [
                  for (var index = 0; index < chapters.length; index++) ...[
                    if (index > 0)
                      ExcludeSemantics(
                        child: SizedBox(
                          width: double.infinity,
                          height: stagger ? 56 : 34,
                          child: CustomPaint(
                            painter: _VoyageConnector(
                              leftToRight: index.isOdd,
                              stagger: stagger,
                            ),
                          ),
                        ),
                      ),
                    Align(
                      alignment: !stagger
                          ? Alignment.center
                          : index.isEven
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: SizedBox(
                        width: bounds.maxWidth * (stagger ? .72 : 1),
                        child: ChapterCard(
                          chapter: chapters[index],
                          number: index + 1,
                          key: ValueKey(chapters[index].id),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        if (chapters.isEmpty) const DevelopmentLevelEntry(),
        if (footer != null) footer!,
        const SizedBox(height: 24),
        SecondaryButton(
          label: context.l10n.returnModes,
          onPressed: () => returnToModes(context),
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: context.l10n.returnMenu,
          onPressed: () => returnToMenu(context),
        ),
      ],
    ),
  );
}

class ChapterCard extends StatelessWidget {
  const ChapterCard({required this.chapter, this.number = 1, super.key});
  final ChapterSummary chapter;
  final int number;
  @override
  Widget build(BuildContext context) => VoyagePanel(
    padding: 12,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/art/port_scene_${(number - 1) % 4 + 1}.webp',
                  width: double.infinity,
                  height: 116,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sun,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.paper, width: 2),
                  ),
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          chapter.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(chapter.description, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        PrimaryButton(
          label: chapter.actionLabel ?? context.l10n.startGame,
          onPressed: chapter.onStart,
        ),
      ],
    ),
  );
}

/// A decorative route between supplied chapter cards, never fake progress.
class _VoyageConnector extends CustomPainter {
  const _VoyageConnector({required this.leftToRight, required this.stagger});
  final bool leftToRight;
  final bool stagger;
  @override
  void paint(Canvas canvas, Size size) {
    final start = !stagger
        ? size.width / 2
        : size.width * (leftToRight ? .36 : .64);
    final end = !stagger
        ? size.width / 2
        : size.width * (leftToRight ? .64 : .36);
    final route = Path()
      ..moveTo(start, 0)
      ..cubicTo(
        start,
        size.height * .8,
        end,
        size.height * .2,
        end,
        size.height,
      );
    final paint = Paint()
      ..color = AppColors.paper
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final metric in route.computeMetrics()) {
      for (double d = 2; d < metric.length; d += 13) {
        canvas.drawPath(
          metric.extractPath(d, (d + 6).clamp(0.0, metric.length).toDouble()),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_VoyageConnector oldDelegate) =>
      leftToRight != oldDelegate.leftToRight || stagger != oldDelegate.stagger;
}

void returnToModes(BuildContext context) => Navigator.popUntil(
  context,
  (route) => route.settings.name == '/modes' || route.isFirst,
);
