// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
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
          ScreenHeading(
            context.l10n.accountManagement,
            subtitle: context.l10n.accountSubtitle,
          ),
          GameCard(
            child: Column(
              children: [
                ProfileAvatar(avatar: profile?.avatar ?? PlayerAvatar.captain),
                const SizedBox(height: 12),
                Text(
                  profile?.name ?? context.l10n.avatarCaptain,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                InfoChip(context.l10n.guestAccount),
                const SizedBox(height: 16),
                Text(context.l10n.localPlayerId),
                SelectableText(profile?.id ?? '—', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(
                  context.l10n.localProfileNotice,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: context.l10n.editProfile,
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/profile'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.l10n.createAccount,
            onPressed: () => Navigator.pushNamed(context, '/register'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.l10n.signIn,
            onPressed: () => Navigator.pushNamed(context, '/login'),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: context.l10n.signOut,
            icon: Icons.logout_rounded,
            onPressed: () => confirmLogout(context, onLogout),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: Text(context.l10n.returnMenu),
          ),
        ],
      ),
    );
  }
}
