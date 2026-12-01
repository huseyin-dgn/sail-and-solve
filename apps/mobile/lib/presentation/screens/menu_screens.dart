// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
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
              label: 'Oyuncu profili',
              icon:
                  AppScope.of(context).profile?.avatar.icon ??
                  Icons.sailing_rounded,
              onPressed: () => Navigator.pushNamed(context, '/profile'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${AppScope.of(context).profile?.name ?? 'Kaptan'}\nMisafir oyuncu',
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AppIconButton(
              label: 'Ayarlar',
              icon: Icons.settings_outlined,
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
          ],
        ),
        const GameBrand(compact: true),
        const SizedBox(height: 8),
        const InfoChip('SENİN LİMANIN', icon: Icons.anchor_rounded),
        const HarborIllustration(height: 290),
        Text(
          'Rotanı çiz, limanı çöz.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Oyna',
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.pushNamed(context, '/modes'),
        ),
        const SizedBox(height: 20),
        SecondaryButton(
          label: 'Limanı keşfet',
          onPressed: () => Navigator.pushNamed(context, '/onboarding'),
        ),
        const SizedBox(height: 16),
        const Text(
          'Liman illüstrasyonu · Oyun henüz hazır değil',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => confirmLogout(context, onEndGuest),
          child: const Text('Misafir oturumunu sonlandır'),
        ),
      ],
    ),
  );
}

class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) => const AppScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeading('Oyun modu', subtitle: 'Hangi rotaya yelken açacaksın?'),
        _ModeCard(
          title: 'Journey',
          subtitle: 'Yeni limanlara uzanan bir yolculuk.',
          icon: Icons.explore_outlined,
          view: HarborView.route,
          color: AppColors.cream,
        ),
        SizedBox(height: 20),
        _ModeCard(
          title: 'Endless',
          subtitle: 'Ufkun ötesine yelken aç.',
          icon: Icons.all_inclusive_rounded,
          view: HarborView.ship,
          color: AppColors.sea,
        ),
        SizedBox(height: 20),
        Text(
          'Modlar henüz geliştirilmedi. Oyun şu anda başlatılamaz.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink),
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
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final HarborView view;
  final Color color;
  @override
  Widget build(BuildContext context) => Semantics(
    enabled: false,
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
          const InfoChip('YAKINDA', icon: Icons.schedule_rounded),
        ],
      ),
    ),
  );
}
