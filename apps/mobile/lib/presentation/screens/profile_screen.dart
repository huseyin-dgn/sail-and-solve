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
    return AppScreen(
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
    return AppScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading(
            context.l10n.chooseAvatar,
            subtitle: context.l10n.avatarSubtitle,
          ),
          ...PlayerAvatar.values.map(
            (avatar) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                selected: session.profile?.avatar == avatar,
                child: OutlinedButton(
                  onPressed: () async {
                    final saved = await runLocalAction(
                      context,
                      () => session.updateAvatar(avatar),
                    );
                    if (saved && context.mounted) Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        ProfileAvatar(avatar: avatar),
                        const SizedBox(width: 14),
                        Expanded(child: Text(avatar.label(context))),
                        if (session.profile?.avatar == avatar)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.ink,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
