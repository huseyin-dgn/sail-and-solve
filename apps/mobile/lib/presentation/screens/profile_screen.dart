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
    return PremiumPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading(
            context.l10n.profileTitle,
            subtitle: context.l10n.profileSubtitle,
          ),
          GameCard(
            child: Column(
              children: [
                ProfileAvatar(
                  avatar: session.profile?.avatar ?? PlayerAvatar.captain,
                  radius: 46,
                ),
                const SizedBox(height: 12),
                Text(
                  session.profile?.name ?? context.l10n.avatarCaptain,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                InfoChip(
                  context.l10n.guestAccount,
                  icon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 16),
                SecondaryButton(
                  label: context.l10n.chooseAvatar,
                  onPressed: () => Navigator.pushNamed(context, '/avatars'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const PlayerProgressionPanel(),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/store'),
            child: Text(context.l10n.storeTitle),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/ranked'),
            child: Text(context.l10n.rankedTitle),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/online'),
            child: Text(context.l10n.onlineAccount),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/daily'),
            child: Text(context.l10n.dailyMissions),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/beta'),
            child: Text(context.l10n.betaContent),
          ),
          const SizedBox(height: 20),
          GameCard(
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                children: [
                  AppTextField(
                    label: context.l10n.username,
                    controller: _name,
                    validator: (value) =>
                        context.l10n.formError(FormRules.name(value)),
                  ),
                  PrimaryButton(
                    label: context.l10n.saveName,
                    icon: Icons.check_rounded,
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: context.l10n.accountManagement,
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/account'),
          ),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: Text(context.l10n.returnMenu),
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
