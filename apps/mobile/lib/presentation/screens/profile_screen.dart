// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/form_rules.dart';
import '../../application/local_app_data.dart';
import '../app_scope.dart';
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
      _name.text = AppScope.of(context).profile?.name ?? 'Kaptan';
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
          const ScreenHeading(
            'Oyuncu profili',
            subtitle: 'Limanına kendi imzanı at.',
          ),
          GameCard(
            child: Column(
              children: [
                ProfileAvatar(
                  avatar: session.profile?.avatar ?? PlayerAvatar.captain,
                ),
                const SizedBox(height: 12),
                Text(
                  session.profile?.name ?? 'Kaptan',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const InfoChip(
                  'Misafir hesap',
                  icon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 16),
                SecondaryButton(
                  label: 'Avatar seç',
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
                    label: 'Kullanıcı adı',
                    controller: _name,
                    validator: FormRules.name,
                  ),
                  PrimaryButton(
                    label: 'Adı kaydet',
                    icon: Icons.check_rounded,
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: 'Hesap yönetimi',
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/account'),
          ),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: const Text('Ana menüye dön'),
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
          const ScreenHeading('Avatar seç', subtitle: 'Denizci ruhunu yansıt.'),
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
                        Expanded(child: Text(avatar.label)),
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
