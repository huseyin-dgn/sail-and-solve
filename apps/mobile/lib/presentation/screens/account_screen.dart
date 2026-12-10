// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/local_actions.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({required this.onLogout, super.key});
  final Future<void> Function() onLogout;
  @override
  Widget build(BuildContext context) {
    final profile = AppScope.of(context).profile;
    return HarborSupportPage(
      title: context.l10n.accountManagement,
      subtitle: context.l10n.accountSubtitle,
      icon: Icons.manage_accounts_rounded,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HarborSupportPanel(
              child: Column(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: HarborSupportColors.gold,
                        width: 2,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ClipOval(
                        child: ProfileAvatar(
                          avatar: profile?.avatar ?? PlayerAvatar.captain,
                          radius: 34,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    profile?.name ?? context.l10n.avatarCaptain,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  InfoChip(
                    context.l10n.guestAccount,
                    color: HarborSupportColors.gold,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.localPlayerId,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: HarborSupportColors.muted),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    profile?.id ?? '—',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.localProfileNotice,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            HarborSupportAction(
              label: context.l10n.editProfile,
              icon: Icons.edit_rounded,
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, '/profile'),
            ),
            const SizedBox(height: 12),
            HarborSupportAction(
              label: context.l10n.createAccount,
              icon: Icons.person_add_alt_1_rounded,
              onPressed: () => Navigator.pushNamed(context, '/register'),
            ),
            const SizedBox(height: 12),
            HarborSupportAction(
              label: context.l10n.signIn,
              icon: Icons.login_rounded,
              onPressed: () => Navigator.pushNamed(context, '/login'),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => confirmLogout(context, onLogout),
              icon: const Icon(Icons.logout_rounded),
              label: Text(context.l10n.signOut, textAlign: TextAlign.center),
              style: FilledButton.styleFrom(
                backgroundColor: HarborSupportColors.gold,
                foregroundColor: HarborSupportColors.deep,
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => returnToMenu(context),
              child: Text(context.l10n.returnMenu),
            ),
          ],
        ),
      ),
    );
  }
}
