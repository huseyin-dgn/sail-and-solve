// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/components.dart';
import '../widgets/landing_scene.dart';
import '../widgets/level_notice_art.dart';
import '../widgets/local_actions.dart';
import '../widgets/voyage_page.dart';

const _menuSea = Color(0xFF062B40);
const _menuGold = Color(0xFFE7BD70);
const _menuCard = Color(0xFF103548);
const _menuCopy = Color(0xFFB4C5CE);
const _menuText = Color(0xFFF1E8D8);

class MainMenu extends StatelessWidget {
  const MainMenu({required this.onEndGuest, super.key});
  final Future<void> Function() onEndGuest;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final profile = app.profile;
    final s = context.l10n;
    final announcement = app.remoteConfig.announcement(
      Localizations.localeOf(context).languageCode,
    );
    return Scaffold(
      backgroundColor: _menuSea,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            // Preserve a portrait menu on wide screens; short screens scroll.
            final width = (viewport.maxHeight * .66)
                .clamp(320.0, 560.0)
                .clamp(0.0, viewport.maxWidth)
                .toDouble();
            final stageWidth =
                viewport.maxWidth <= 480 &&
                    viewport.maxWidth <= viewport.maxHeight
                ? viewport.maxWidth
                : width;
            final inset = (stageWidth * .055).clamp(12.0, 28.0).toDouble();
            return Center(
              child: SizedBox(
                key: const ValueKey('harbor-portrait-stage'),
                width: stageWidth,
                height: viewport.maxHeight,
                child: SingleChildScrollView(
                  key: const ValueKey('harbor-landing-scroll'),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: viewport.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _MenuProfile(
                                    avatar:
                                        profile?.avatar ?? PlayerAvatar.captain,
                                    greeting: s.playerGreeting(
                                      profile?.name ?? s.avatarCaptain,
                                    ),
                                    label: s.profileTitle,
                                    onPressed: () => Navigator.pushNamed(
                                      context,
                                      '/profile',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              IconButton(
                                tooltip: s.settings,
                                style: IconButton.styleFrom(
                                  backgroundColor: _menuCard,
                                  foregroundColor: _menuGold,
                                  minimumSize: const Size(48, 48),
                                  side: const BorderSide(color: _menuGold),
                                  shape: const CircleBorder(),
                                ),
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/settings'),
                                icon: const Icon(Icons.settings_rounded),
                              ),
                            ],
                          ),
                        ),
                        _MenuHero(width: stageWidth),
                        Padding(
                          padding: EdgeInsets.fromLTRB(inset, 8, inset, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const HarborLevelNoticeAction(),
                              if (announcement.isNotEmpty) ...[
                                LandingNote(announcement),
                                const SizedBox(height: 12),
                              ],
                              _MenuModeCard(
                                key: const ValueKey('premium-journey'),
                                title: 'Journey',
                                subtitle: s.journeyDescription,
                                artwork: 'assets/art/menu_journey_coast.webp',
                                icon: Icons.explore_outlined,
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/chapters'),
                              ),
                              const SizedBox(height: 14),
                              _MenuModeCard(
                                key: const ValueKey('premium-endless'),
                                title: 'Endless',
                                subtitle: s.endlessDescription,
                                artwork: 'assets/art/menu_endless_cargo.webp',
                                icon: Icons.all_inclusive_rounded,
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  '/endless-run',
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            inset + 8,
                            8,
                            inset + 8,
                            10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _MenuUtility(
                                label: s.helpCenter,
                                icon: Icons.menu_book_rounded,
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/help'),
                              ),
                              const SizedBox(height: 10),
                              _MenuUtility(
                                label: s.about,
                                icon: Icons.info_outline_rounded,
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/about'),
                              ),
                              const SizedBox(height: 14),
                              const Divider(color: Color(0xFF345366)),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: _menuCopy,
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 10,
                                  ),
                                ),
                                onPressed: () =>
                                    confirmLogout(context, onEndGuest),
                                icon: const Icon(Icons.logout_rounded),
                                label: Text(
                                  s.endGuest,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The avatar and the whole capsule open the actual player profile.
class _MenuProfile extends StatelessWidget {
  const _MenuProfile({
    required this.avatar,
    required this.greeting,
    required this.label,
    required this.onPressed,
  });
  final PlayerAvatar avatar;
  final String greeting, label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.textScalerOf(context).scale(13) > 16 ? 300 : 220,
      ),
      child: OutlinedButton(
        key: const ValueKey('menu-profile-capsule'),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 56),
          backgroundColor: _menuCard,
          foregroundColor: _menuText,
          side: const BorderSide(color: _menuGold),
          padding: const EdgeInsets.fromLTRB(5, 4, 12, 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 48,
              child: ClipOval(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _menuSea,
                    border: Border.all(color: _menuGold, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: ProfileAvatar(avatar: avatar, radius: 18),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            const SizedBox(
              height: 24,
              child: VerticalDivider(width: 1, thickness: 1, color: _menuGold),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                greeting,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MenuHero extends StatelessWidget {
  const _MenuHero({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    final requested = width * MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = requested <= 512
        ? 512
        : requested <= 768
        ? 768
        : 941;
    return Column(
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.anchor_rounded, color: _menuGold, size: 34),
        const SizedBox(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (width * .10).clamp(36.0, 48.0).toDouble(),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Row(
                  children: [
                    Expanded(child: Divider(color: _menuGold, thickness: 1)),
                    SizedBox(width: 18),
                    Expanded(child: Divider(color: _menuGold, thickness: 1)),
                  ],
                ),
                DecoratedBox(
                  decoration: const BoxDecoration(color: _menuSea),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'Sail & Solve',
                      key: const ValueKey('sail-brand-art'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: (width * .078).clamp(24.0, 42.0).toDouble(),
                        fontWeight: FontWeight.w700,
                        color: _menuText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        RepaintBoundary(
          child: SizedBox(
            width: double.infinity,
            height: width * .40,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/art/menu_day_harbor.webp',
                  key: const ValueKey('full-bleed-harbor-art'),
                  fit: BoxFit.cover,
                  cacheWidth: decodeWidth,
                  filterQuality: FilterQuality.low,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stack) =>
                      const ColoredBox(color: _menuSea),
                ),
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          _menuSea,
                          Colors.transparent,
                          Colors.transparent,
                          _menuSea,
                        ],
                        stops: [0, .10, .90, 1],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuModeCard extends StatelessWidget {
  const _MenuModeCard({
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.icon,
    required this.onPressed,
    super.key,
  });
  final String title, subtitle, artwork;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    clipBehavior: Clip.antiAlias,
    style: OutlinedButton.styleFrom(
      backgroundColor: _menuCard,
      foregroundColor: _menuText,
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.zero,
      side: const BorderSide(color: _menuGold, width: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
    ),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final artWidth = bounds.maxWidth * (scale > 1.4 ? .26 : .39);
        return Stack(
          children: [
            Positioned(
              left: 1.5,
              top: 1.5,
              bottom: 1.5,
              width: artWidth,
              child: RepaintBoundary(
                child: ClipPath(
                  clipper: const _MenuArtClipper(),
                  child: Image.asset(
                    artwork,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.low,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) =>
                        const ColoredBox(color: _menuSea),
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (bounds.maxWidth * .36)
                    .clamp(120.0, 175.0)
                    .toDouble(),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(artWidth + 5, 10, 9, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(icon, size: 25, color: _menuGold),
                          const SizedBox(height: 3),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: _menuText,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: _menuCopy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 25,
                      color: _menuGold,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Static curved edge inspired by the approved card silhouette.
class _MenuArtClipper extends CustomClipper<Path> {
  const _MenuArtClipper();
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..cubicTo(
      size.width * .83,
      size.height * .30,
      size.width * .87,
      size.height,
      size.width * .65,
      size.height,
    )
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant _MenuArtClipper oldClipper) => false;
}

class _MenuUtility extends StatelessWidget {
  const _MenuUtility({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      backgroundColor: _menuCard,
      foregroundColor: _menuText,
      side: const BorderSide(color: Color(0xFF527080)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    icon: Icon(icon, color: _menuGold),
    label: Text(label, textAlign: TextAlign.center),
  );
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
