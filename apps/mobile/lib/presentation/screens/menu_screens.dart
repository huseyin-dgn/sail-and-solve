// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_visuals.dart';
import '../widgets/components.dart';
import '../widgets/landing_scene.dart';
import '../widgets/local_actions.dart';
import '../widgets/premium_ui.dart';
import '../widgets/voyage_page.dart';

class MainMenu extends StatelessWidget {
  const MainMenu({required this.onEndGuest, super.key});
  final Future<void> Function() onEndGuest;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final profile = app.profile;
    final announcement = app.remoteConfig.announcement(
      Localizations.localeOf(context).languageCode,
    );
    return PremiumLanding(
      header: Row(
        children: [
          AppIconButton(
            label: context.l10n.profileTitle,
            icon: profile?.avatar.icon ?? Icons.sailing_rounded,
            iconWidget: ProfileAvatar(
              avatar: profile?.avatar ?? PlayerAvatar.captain,
              radius: 20,
            ),
            onPressed: () => Navigator.pushNamed(context, '/profile'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: PremiumPalette.panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PremiumPalette.line, width: 1),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44073456),
                      offset: Offset(0, 3),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  child: Text(
                    context.l10n.playerGreeting(
                      profile?.name ?? context.l10n.avatarCaptain,
                    ),
                    style: const TextStyle(
                      color: PremiumPalette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppIconButton(
            label: context.l10n.settings,
            icon: Icons.settings_rounded,
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      controls: [
        if (announcement.isNotEmpty) ...[
          LandingNote(announcement),
          const SizedBox(height: 8),
        ],
        PremiumModeCard(
          key: const ValueKey('premium-journey'),
          title: 'Journey',
          subtitle: context.l10n.journeyDescription,
          artwork: 'assets/art/voyage_panorama.webp',
          onPressed: () => Navigator.pushNamed(context, '/chapters'),
        ),
        const SizedBox(height: 12),
        PremiumModeCard(
          key: const ValueKey('premium-endless'),
          title: 'Endless',
          subtitle: context.l10n.endlessDescription,
          artwork: 'assets/art/endless_ship.webp',
          onPressed: () => Navigator.pushNamed(context, '/endless-run'),
        ),
        const SizedBox(height: 18),
        SecondaryButton(
          label: context.l10n.harborGuide,
          icon: Icons.explore_outlined,
          onPressed: () => Navigator.pushNamed(context, '/onboarding'),
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: context.l10n.helpCenter,
          icon: Icons.menu_book_rounded,
          onPressed: () => Navigator.pushNamed(context, '/help'),
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: context.l10n.about,
          icon: Icons.info_outline_rounded,
          onPressed: () => Navigator.pushNamed(context, '/about'),
        ),
        const SizedBox(height: 12),
        LandingNote(context.l10n.artNotice),
        const SizedBox(height: 12),
        SecondaryButton(
          label: context.l10n.endGuest,
          icon: Icons.logout_rounded,
          onPressed: () => confirmLogout(context, onEndGuest),
        ),
      ],
    );
  }
}

class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) => VoyagePage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VoyagePanel(
          padding: 12,
          child: Column(
            children: [
              Text(
                context.l10n.gameMode,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 5),
              Text(context.l10n.modeSubtitle, textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _ModeCard(
          title: 'Journey',
          subtitle: context.l10n.journeyDescription,
          icon: Icons.explore_outlined,
          artwork: 'assets/art/voyage_panorama.webp',
          onPressed: () => Navigator.pushNamed(context, '/journey'),
        ),
        const SizedBox(height: 18),
        _ModeCard(
          title: 'Endless',
          subtitle: context.l10n.endlessDescription,
          icon: Icons.all_inclusive_rounded,
          artwork: 'assets/art/endless_ship.webp',
          onPressed: () => Navigator.pushNamed(context, '/endless'),
        ),
        const SizedBox(height: 18),
        LandingNote(context.l10n.gameUnavailable),
      ],
    ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.artwork,
    required this.onPressed,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final String artwork;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onPressed,
      child: VoyagePanel(
        padding: 14,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide =
                bounds.maxWidth >= 270 &&
                MediaQuery.textScalerOf(context).scale(16) <= 20;
            final copy = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: AppColors.ink, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 10),
                InfoChip(context.l10n.comingSoon, icon: Icons.schedule_rounded),
              ],
            );
            final art = ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: ExcludeSemantics(
                child: Image.asset(
                  artwork,
                  width: wide ? bounds.maxWidth * .37 : double.infinity,
                  height: wide ? 126 : 120,
                  fit: BoxFit.cover,
                ),
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  Row(
                    children: [
                      art,
                      const SizedBox(width: 10),
                      Expanded(child: copy),
                    ],
                  )
                else ...[
                  copy,
                  const SizedBox(height: 10),
                  art,
                ],
                const SizedBox(height: 12),
                PrimaryButton(
                  label: context.l10n.continueLabel,
                  icon: Icons.arrow_forward_rounded,
                  onPressed: onPressed,
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
