// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, textAlign: TextAlign.center),
    ),
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) =>
      IconButton(tooltip: label, onPressed: onPressed, icon: Icon(icon));
}

class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key});
  @override
  Widget build(BuildContext context) => AppIconButton(
    label: 'Geri dön',
    icon: Icons.arrow_back_rounded,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

class AppTextField extends StatefulWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.validator,
    this.password = false,
    this.keyboardType,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final bool password;
  final TextInputType? keyboardType;
  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _hidden = true;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      obscureText: widget.password && _hidden,
      autocorrect: false,
      enableSuggestions: !widget.password,
      keyboardType: widget.keyboardType,
      decoration: InputDecoration(
        labelText: widget.label,
        errorMaxLines: 3,
        suffixIcon: widget.password
            ? IconButton(
                tooltip: _hidden ? 'Şifreyi göster' : 'Şifreyi gizle',
                onPressed: () => setState(() => _hidden = !_hidden),
                icon: Icon(
                  _hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
    ),
  );
}

class ScreenHeading extends StatelessWidget {
  const ScreenHeading(this.title, {this.subtitle, super.key});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      if (subtitle != null) ...[
        const SizedBox(height: 8),
        Text(subtitle!, style: Theme.of(context).textTheme.bodyLarge),
      ],
      const SizedBox(height: 24),
    ],
  );
}

class GameCard extends StatelessWidget {
  const GameCard({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColors.paper,
      borderRadius: BorderRadius.circular(28),
      boxShadow: [
        BoxShadow(
          color: AppColors.ink.withValues(alpha: 0.07),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Misafir oyuncu avatarı',
    child: const CircleAvatar(
      radius: 24,
      backgroundColor: AppColors.sea,
      foregroundColor: AppColors.ink,
      child: Icon(Icons.sailing_rounded),
    ),
  );
}

class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key});
  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(semanticsLabel: 'Yükleniyor'),
  );
}

Future<void> showInfo(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Tamam'),
      ),
    ],
  ),
);

class OceanBackground extends StatelessWidget {
  const OceanBackground({required this.child, this.calm = false, super.key});
  final Widget child;
  final bool calm;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: calm
            ? [AppColors.paper, AppColors.cream]
            : [AppColors.sea, AppColors.ocean],
      ),
    ),
    child: child,
  );
}

class AppScreen extends StatelessWidget {
  const AppScreen({
    required this.child,
    this.calm = false,
    this.back = true,
    super.key,
  });
  final Widget child;
  final bool calm;
  final bool back;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: OceanBackground(
      calm: calm,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (back)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: AppBackButton(),
                  ),
                if (back) const SizedBox(height: 20),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class GameBrand extends StatelessWidget {
  const GameBrand({super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(22),
        decoration: const BoxDecoration(
          color: AppColors.cream,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.sailing_rounded,
          size: 54,
          color: AppColors.ink,
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Sail & Solve',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 10),
      const Text(
        'Yelken aç. Keşfet. Çöz.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.ink, fontSize: 17),
      ),
      const SizedBox(height: 32),
    ],
  );
}
