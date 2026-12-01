// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../widgets/components.dart';
import '../widgets/local_actions.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({required this.onLogout, super.key});
  final Future<void> Function() onLogout;
  @override
  Widget build(BuildContext context) {
    final profile = AppScope.of(context).profile;
    return AppScreen(
      calm: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScreenHeading(
            'Hesap yönetimi',
            subtitle: 'Bu cihazdaki misafir hesabın.',
          ),
          GameCard(
            child: Column(
              children: [
                ProfileAvatar(avatar: profile?.avatar ?? PlayerAvatar.captain),
                const SizedBox(height: 12),
                Text(
                  profile?.name ?? 'Kaptan',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const InfoChip('Misafir hesap'),
                const SizedBox(height: 16),
                const Text('Yerel oyuncu kimliği'),
                SelectableText(profile?.id ?? '—', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                const Text(
                  'Profilin yalnızca bu cihazda saklanır. Hesap servisi ve bulut eşitleme henüz bağlı değil.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: 'Profili düzenle',
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/profile'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Hesap oluştur',
            onPressed: () => Navigator.pushNamed(context, '/register'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Giriş yap',
            onPressed: () => Navigator.pushNamed(context, '/login'),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Oturumu kapat',
            icon: Icons.logout_rounded,
            onPressed: () => confirmLogout(context, onLogout),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: const Text('Ana menüye dön'),
          ),
        ],
      ),
    );
  }
}
