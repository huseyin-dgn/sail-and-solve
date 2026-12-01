// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import 'avatar_visuals.dart';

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
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: onPressed == null
            ? []
            : [
                const BoxShadow(
                  color: AppColors.sunShade,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label, textAlign: TextAlign.center),
      ),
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
    label: context.l10n.back,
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
                tooltip: _hidden
                    ? context.l10n.showPassword
                    : context.l10n.hidePassword,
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
  const GameCard({
    required this.child,
    this.color = AppColors.paper,
    super.key,
  });
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(
        color: AppColors.paper.withValues(alpha: .7),
        width: 2,
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.ink.withValues(alpha: 0.07),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({this.avatar = PlayerAvatar.captain, super.key});
  final PlayerAvatar avatar;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.avatarLabel(avatar.label(context)),
    child: CircleAvatar(
      radius: 24,
      backgroundColor: AppColors.sea,
      foregroundColor: AppColors.ink,
      child: Icon(avatar.icon),
    ),
  );
}

class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(semanticsLabel: context.l10n.loading),
  );
}

Future<void> showInfo(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.ok),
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
    child: CustomPaint(painter: _OceanPattern(calm), child: child),
  );
}

class _OceanPattern extends CustomPainter {
  const _OceanPattern(this.calm);
  final bool calm;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.paper.withValues(alpha: calm ? .22 : .16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (double y = 80; y < size.height; y += 95) {
      final path = Path()..moveTo(0, y);
      for (double x = 0; x < size.width; x += 100) {
        path.relativeCubicTo(25, -16, 75, 16, 100, 0);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_OceanPattern oldDelegate) => calm != oldDelegate.calm;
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
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (back)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: const AppBackButton(),
                  ),
                if (back) const SizedBox(height: 12),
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
  const GameBrand({this.compact = false, super.key});
  final bool compact;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 16),
      if (!compact)
        Text(
          context.l10n.gameCategory,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 3,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      const SizedBox(height: 6),
      Text(
        'Sail & Solve',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
          fontSize: compact ? 32 : 42,
          letterSpacing: -1.5,
          shadows: [
            const Shadow(color: AppColors.cream, offset: const Offset(0, 2)),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (!compact)
        Text(
          context.l10n.tagline,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.ink, fontSize: 17),
        ),
      const SizedBox(height: 12),
    ],
  );
}

class InfoChip extends StatelessWidget {
  InfoChip(
    this.label, {
    this.icon = Icons.anchor_rounded,
    this.color = AppColors.cream,
    super.key,
  });
  final String label;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.ink),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
