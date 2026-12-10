// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/form_rules.dart';
import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_visuals.dart';
import '../widgets/components.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/local_actions.dart';
import '../widgets/player_progression_widgets.dart';
import '../widgets/premium_ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _name.text =
          AppScope.of(context).profile?.name ?? context.l10n.avatarCaptain;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final session = AppScope.of(context);
    await runLocalAction(context, () => session.updateName(_name.text));
    if (mounted) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final l = context.l10n;
    final profile = session.profile;
    return HarborSupportPage(
      title: l.profileTitle,
      subtitle: l.profileSubtitle,
      icon: Icons.anchor_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HarborSupportPanel(
            padding: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: TextButton(
                    key: const ValueKey('profile-avatar-picker'),
                    style: TextButton.styleFrom(
                      foregroundColor: HarborSupportColors.gold,
                    ),
                    onPressed: () => Navigator.pushNamed(context, '/avatars'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            SizedBox.square(
                              dimension: 112,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: HarborSupportColors.deep,
                                  border: Border.all(
                                    color: HarborSupportColors.gold,
                                    width: 3,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(5),
                                  child: ClipOval(
                                    child: ProfileAvatar(
                                      avatar:
                                          profile?.avatar ??
                                          PlayerAvatar.captain,
                                      radius: 46,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: HarborSupportColors.deep,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: HarborSupportColors.gold,
                                ),
                              ),
                              child: const Icon(
                                Icons.edit_rounded,
                                color: HarborSupportColors.gold,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(l.chooseAvatar, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
                Text(
                  profile?.name ?? l.avatarCaptain,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HarborSupportColors.text,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: InfoChip(
                    l.guestAccount,
                    color: HarborSupportColors.gold,
                  ),
                ),
                const SizedBox(height: 16),
                Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: l.username,
                        prefixIcon: Icons.person_outline_rounded,
                        controller: _name,
                        validator: (value) =>
                            l.formError(FormRules.name(value)),
                      ),
                      PrimaryButton(
                        label: l.saveName,
                        icon: Icons.check_rounded,
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const PlayerProgressionPanel(harborStyle: true),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HarborSupportAction(
            label: l.storeTitle,
            icon: Icons.storefront_rounded,
            onPressed: () => Navigator.pushNamed(context, '/store'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.rankedTitle,
            icon: Icons.emoji_events_rounded,
            onPressed: () => Navigator.pushNamed(context, '/ranked'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.dailyMissions,
            icon: Icons.event_available_rounded,
            onPressed: () => Navigator.pushNamed(context, '/daily'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.onlineAccount,
            icon: Icons.manage_accounts_rounded,
            onPressed: () => Navigator.pushNamed(context, '/online'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.betaContent,
            icon: Icons.apps_rounded,
            onPressed: () => Navigator.pushNamed(context, '/beta'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: HarborSupportColors.gold,
              foregroundColor: HarborSupportColors.deep,
              minimumSize: const Size(48, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: Text(l.accountManagement, textAlign: TextAlign.center),
            icon: const Icon(Icons.manage_accounts_rounded),
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/account'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: Text(l.returnMenu),
          ),
        ],
      ),
    );
  }
}

class AvatarSelectionScreen extends StatelessWidget {
  const AvatarSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    return PremiumPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading(
            context.l10n.chooseAvatar,
            subtitle: context.l10n.avatarSubtitle,
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
              final columns = !largeText && constraints.maxWidth >= 310
                  ? 4
                  : constraints.maxWidth >= 220
                  ? 2
                  : 1;
              const spacing = 10.0;
              final width =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final avatar in PlayerAvatar.values)
                    SizedBox(
                      width: width,
                      child: Semantics(
                        selected: session.profile?.avatar == avatar,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                            side: BorderSide(
                              color: session.profile?.avatar == avatar
                                  ? AppColors.sunShade
                                  : AppColors.cream,
                              width: session.profile?.avatar == avatar
                                  ? 3
                                  : 1.5,
                            ),
                          ),
                          onPressed: () async {
                            final saved = await runLocalAction(
                              context,
                              () => session.updateAvatar(avatar),
                            );
                            if (saved && context.mounted)
                              Navigator.pop(context);
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ProfileAvatar(
                                avatar: avatar,
                                radius: columns == 4 ? 24 : 30,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                avatar.label(context),
                                textAlign: TextAlign.center,
                              ),
                              if (session.profile?.avatar == avatar)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.sunShade,
                                )
                              else
                                const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
