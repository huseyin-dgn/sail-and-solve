// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_visuals.dart';
import '../widgets/components.dart';
import '../widgets/harbor_illustration.dart';
import '../widgets/local_actions.dart';

class MainMenu extends StatelessWidget {
  const MainMenu({required this.onEndGuest, super.key});
  final Future<void> Function() onEndGuest;

  @override
  Widget build(BuildContext context) => AppScreen(
    back: false,
    child: Column(
      children: [
        Row(
          children: [
            AppIconButton(
              label: context.l10n.profileTitle,
              icon:
                  AppScope.of(context).profile?.avatar.icon ??
                  Icons.sailing_rounded,
              onPressed: () => Navigator.pushNamed(context, '/profile'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.playerGreeting(
                  AppScope.of(context).profile?.name ??
                      context.l10n.avatarCaptain,
                ),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AppIconButton(
              label: context.l10n.settings,
              icon: Icons.settings_outlined,
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
          ],
        ),
        const GameBrand(compact: true),
        const SizedBox(height: 8),
        InfoChip(context.l10n.yourHarbor, icon: Icons.anchor_rounded),
        const HarborIllustration(height: 290),
        Text(
          context.l10n.menuTagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: context.l10n.play,
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.pushNamed(context, '/modes'),
        ),
        const SizedBox(height: 20),
        SecondaryButton(
          label: context.l10n.harborGuide,
          onPressed: () => Navigator.pushNamed(context, '/onboarding'),
        ),
        const SizedBox(height: 16),
        Text(
          context.l10n.artNotice,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.ink, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => confirmLogout(context, onEndGuest),
          child: Text(context.l10n.endGuest),
        ),
      ],
    ),
  );
}

class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) => AppScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeading(
          context.l10n.gameMode,
          subtitle: context.l10n.modeSubtitle,
        ),
        _ModeCard(
          title: 'Journey',
          subtitle: context.l10n.journeyDescription,
          icon: Icons.explore_outlined,
          view: HarborView.route,
          color: AppColors.cream,
          onPressed: () => Navigator.pushNamed(context, '/journey'),
        ),
        const SizedBox(height: 20),
        _ModeCard(
          title: 'Endless',
          subtitle: context.l10n.endlessDescription,
          icon: Icons.all_inclusive_rounded,
          view: HarborView.ship,
          color: AppColors.sea,
          onPressed: () => Navigator.pushNamed(context, '/endless'),
        ),
        const SizedBox(height: 20),
        Text(
          context.l10n.gameUnavailable,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.ink),
        ),
      ],
    ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.view,
    required this.color,
    required this.onPressed,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final HarborView view;
  final Color color;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onPressed,
      child: GameCard(
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 28, color: AppColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    softWrap: true,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ],
            ),
            HarborIllustration(view: view, height: 130),
            Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 12),
            InfoChip(context.l10n.comingSoon, icon: Icons.schedule_rounded),
            const SizedBox(height: 12),
            SecondaryButton(
              label: context.l10n.continueLabel,
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    ),
  );
}
