// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import 'avatar_visuals.dart';
import 'harbor_stage.dart';
import 'premium_ui.dart';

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
  Widget build(BuildContext context) => PremiumTheme.active(context)
      ? SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label, textAlign: TextAlign.center),
          ),
        )
      : SizedBox(
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: onPressed == null
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFD875), Color(0xFFF0B844)],
                    ),
              border: onPressed == null
                  ? null
                  : Border.all(color: const Color(0xFFFFE4AC), width: 1.5),
              boxShadow: onPressed == null
                  ? []
                  : const [
                      BoxShadow(color: Color(0xFFB07D2C), offset: Offset(0, 3)),
                      BoxShadow(
                        color: Color(0x44003557),
                        offset: Offset(0, 5),
                        blurRadius: 6,
                      ),
                    ],
            ),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: AppColors.ink,
                shadowColor: Colors.transparent,
                minimumSize: const Size(48, 60),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: onPressed,
              icon: Icon(icon, size: 26),
              label: Text(label, textAlign: TextAlign.center),
            ),
          ),
        );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => PremiumTheme.active(context)
      ? SizedBox(
          width: double.infinity,
          child: icon == null
              ? OutlinedButton(
                  onPressed: onPressed,
                  child: Text(label, textAlign: TextAlign.center),
                )
              : OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon),
                  label: Text(label, textAlign: TextAlign.center),
                ),
        )
      : SizedBox(
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: onPressed == null
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFDF5E6), Color(0xFFF1DFC1)],
                    ),
              boxShadow: onPressed == null
                  ? []
                  : const [
                      BoxShadow(color: Color(0xFFAA9170), offset: Offset(0, 2)),
                      BoxShadow(
                        color: Color(0x44003557),
                        offset: Offset(0, 4),
                        blurRadius: 6,
                      ),
                    ],
            ),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: Colors.transparent,
                minimumSize: const Size(48, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                side: const BorderSide(color: Color(0xFFFFF9E7), width: 1.5),
              ),
              onPressed: onPressed,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 24),
                    const SizedBox(width: 10),
                  ],
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
            ),
          ),
        );
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.iconWidget,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Widget? iconWidget;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: iconWidget ?? Icon(icon),
  );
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
    this.prefixIcon,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final bool password;
  final TextInputType? keyboardType;
  final IconData? prefixIcon;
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
        prefixIcon: widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: GameCard(
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ],
      ),
    ),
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
  Widget build(BuildContext context) => PremiumTheme.active(context)
      ? PremiumPanel(child: child)
      : Container(
          width: double.infinity,
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 360 ? 16 : 20,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, Color.lerp(color, AppColors.cream, .45)!],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.white.withValues(alpha: .85),
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(color: Color(0xFFCEB78E), offset: Offset(0, 4)),
              BoxShadow(
                color: Color(0x3308345D),
                blurRadius: 12,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    this.avatar = PlayerAvatar.captain,
    this.radius = 24,
    super.key,
  });
  final PlayerAvatar avatar;
  final double radius;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.avatarLabel(avatar.label(context)),
    child: CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.sea,
      foregroundColor: AppColors.ink,
      foregroundImage: AssetImage(avatar.artAsset),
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
  Widget build(BuildContext context) => HarborStage(calm: calm, child: child);
}

class AppScreen extends StatelessWidget {
  const AppScreen({
    required this.child,
    this.calm = false,
    this.back = true,
    this.hero = false,
    super.key,
  });
  final Widget child;
  final bool calm;
  final bool back;
  final bool hero;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF073653),
    body: OceanBackground(
      calm: calm,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final inset = bounds.maxWidth < 360 ? 12.0 : 18.0;
            return ListView(
              padding: EdgeInsets.fromLTRB(inset, 10, inset, 30),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (back) ...[
                  const Row(
                    children: [
                      AppBackButton(),
                      SizedBox(width: 8),
                      Expanded(child: HarborPageLogo()),
                      SizedBox(width: 56),
                    ],
                  ),
                  SizedBox(height: hero ? bounds.maxWidth * .19 : 12),
                ],
                child,
              ],
            );
          },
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
      const SizedBox(height: 8),
      Semantics(
        label: 'Sail & Solve',
        image: true,
        child: ExcludeSemantics(
          child: Image.asset(
            'assets/art/brand.png',
            key: const ValueKey('sail-brand-art'),
            height: compact ? 108 : 148,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Text(
              'Sail & Solve',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ),
      ),
      if (!compact) ...[
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.sun,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(color: AppColors.sunShade, offset: Offset(0, 3)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              context.l10n.gameCategory,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ],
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
