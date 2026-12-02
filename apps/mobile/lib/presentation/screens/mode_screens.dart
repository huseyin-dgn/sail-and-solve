// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import '../prototype/development_level_entry.dart';
import '../prototype/prototype_l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/components.dart';
import '../widgets/harbor_illustration.dart';
import '../widgets/local_actions.dart';

class ModeDetailScreen extends StatelessWidget {
  const ModeDetailScreen({required this.journey, super.key});
  final bool journey;
  @override
  Widget build(BuildContext context) => AppScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeading(
          journey ? 'Journey' : 'Endless',
          subtitle: journey
              ? context.l10n.journeyDescription
              : context.l10n.endlessDescription,
        ),
        GameCard(
          color: journey ? AppColors.cream : AppColors.sea,
          child: Column(
            children: [
              HarborIllustration(
                view: journey ? HarborView.route : HarborView.ship,
                height: 170,
              ),
              Text(
                journey
                    ? context.l10n.journeyDetail
                    : context.l10n.endlessDetail,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (journey)
          PrimaryButton(
            label: context.l10n.selectChapters,
            onPressed: () => Navigator.pushNamed(context, '/chapters'),
          )
        else
          PrimaryButton(
            label: context.l10n.startGame,
            icon: Icons.play_arrow_rounded,
            onPressed: null,
          ),
        const SizedBox(height: 16),
        Text(journey ? PrototypeL10n(context).t('description') : context.l10n.gameUnavailable, textAlign: TextAlign.center),
        TextButton(
          onPressed: () => returnToModes(context),
          child: Text(context.l10n.returnModes),
        ),
        TextButton(
          onPressed: () => returnToMenu(context),
          child: Text(context.l10n.returnMenu),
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
  });
  final String id;
  final String title;
  final String description;
}

class ChapterSelectionScreen extends StatelessWidget {
  const ChapterSelectionScreen({this.chapters = const [], super.key});
  final List<ChapterSummary> chapters;
  @override
  Widget build(BuildContext context) => AppScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeading(
          context.l10n.chapterSelection,
          subtitle: context.l10n.chapterSubtitle,
        ),
        if (chapters.isEmpty)
          GameCard(
            child: Column(
              children: [
                const Icon(
                  Icons.explore_outlined,
                  size: 52,
                  color: AppColors.ink,
                ),
                const SizedBox(height: 20),
                Text(
                  context.l10n.noChaptersTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.noChaptersMessage,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          ...chapters.map(
            (chapter) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ChapterCard(chapter: chapter, key: ValueKey(chapter.id)),
            ),
          ),
        if (chapters.isEmpty) const DevelopmentLevelEntry(),
        const SizedBox(height: 20),
        TextButton(
          onPressed: () => returnToModes(context),
          child: Text(context.l10n.returnModes),
        ),
        TextButton(
          onPressed: () => returnToMenu(context),
          child: Text(context.l10n.returnMenu),
        ),
      ],
    ),
  );
}

class ChapterCard extends StatelessWidget {
  const ChapterCard({required this.chapter, super.key});
  final ChapterSummary chapter;
  @override
  Widget build(BuildContext context) => GameCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(chapter.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(chapter.description),
        const SizedBox(height: 16),
        PrimaryButton(label: context.l10n.startGame, onPressed: null),
      ],
    ),
  );
}

void returnToModes(BuildContext context) => Navigator.popUntil(
  context,
  (route) => route.settings.name == '/modes' || route.isFirst,
);
