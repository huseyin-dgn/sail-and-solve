// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/components.dart';

class MainMenu extends StatelessWidget {
  const MainMenu({required this.onEndGuest, super.key});
  final VoidCallback onEndGuest;

  @override
  Widget build(BuildContext context) => AppScreen(
    back: false,
    child: Column(
      children: [
        Row(
          children: [
            const ProfileAvatar(),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Merhaba, kaptan!\nMisafir oyuncu',
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AppIconButton(
              label: 'Oyuncu profili',
              icon: Icons.person_outline_rounded,
              onPressed: () => showInfo(
                context,
                title: 'Misafir oyuncu',
                message: 'Misafir oturumun açık. Profil düzenleme ve avatar seçimi sonraki aşamada eklenecek.',
              ),
            ),
            const SizedBox(width: 4),
            AppIconButton(
              label: 'Ayarlar',
              icon: Icons.settings_outlined,
              onPressed: () => showInfo(
                context,
                title: 'Ayarlar',
                message: 'Ses, titreşim ve dil tercihleri sonraki aşamada eklenecek.',
              ),
            ),
          ],
        ),
        const GameBrand(),
        const HarborArtSlot(),
        const SizedBox(height: 28),
        PrimaryButton(
          label: 'Oyna',
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.pushNamed(context, '/modes'),
        ),
        const SizedBox(height: 16),
        const Text(
          'Bir sonraki yolculuğuna hazır mısın?',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: onEndGuest,
          child: const Text('Misafir oturumunu sonlandır'),
        ),
      ],
    ),
  );
}

/// Replace this UI slot with the future F3 isometric harbor artwork.
/// It deliberately contains no generated scene or game entities.
class HarborArtSlot extends StatelessWidget {
  const HarborArtSlot({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 200),
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: AppColors.sea,
      borderRadius: BorderRadius.circular(32),
      border: Border.all(
        color: AppColors.paper.withValues(alpha: 0.65),
        width: 2,
      ),
    ),
    child: Column(
      children: [
        const Icon(Icons.waves_rounded, size: 48, color: AppColors.ink),
        const SizedBox(height: 16),
        Text(
          'Ufukta yeni bir liman var.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Liman görünümü burada yer alacak.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink),
        ),
      ],
    ),
  );
}

/// Navigation destination required by UI-05; mode flows remain deferred.
class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) => const AppScreen(
    calm: true,
    child: Column(
      children: [
        ScreenHeading('Oyun modu', subtitle: 'Yeni rotalar hazırlanıyor.'),
        GameCard(
          child: Column(
            children: [
              Icon(Icons.explore_outlined, size: 48, color: AppColors.ink),
              SizedBox(height: 16),
              Text(
                'Journey & Endless',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Mod seçimi ve bölüm ekranları henüz hazır değil. Oyun şu anda başlatılamaz.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
