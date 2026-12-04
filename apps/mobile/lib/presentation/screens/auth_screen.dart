// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/auth_service.dart';
import '../../application/form_rules.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/landing_scene.dart';
import '../widgets/local_actions.dart';
import '../widgets/voyage_page.dart';

enum AuthKind { login, register, reset }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.kind,
    required this.service,
    required this.onGuest,
    super.key,
  });
  final AuthKind kind;
  final AuthService service;
  final Future<void> Function() onGuest;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;

  String get _title => switch (widget.kind) {
    AuthKind.login => context.l10n.signIn,
    AuthKind.register => context.l10n.createAccount,
    AuthKind.reset => context.l10n.forgotPassword,
  };

  @override
  void dispose() {
    for (final controller in [_name, _email, _password, _confirmation]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || !widget.service.isAvailable || _busy)
      return;
    setState(() => _busy = true);
    try {
      switch (widget.kind) {
        case AuthKind.login:
          await widget.service.signIn(_email.text.trim(), _password.text);
        case AuthKind.register:
          await widget.service.register(
            _name.text.trim(),
            _email.text.trim(),
            _password.text,
          );
        case AuthKind.reset:
          await widget.service.resetPassword(_email.text.trim());
      }
      if (mounted)
        await showInfo(
          context,
          title: _title,
          message: context.l10n.onlineCheckAccount,
        );
    } catch (_) {
      if (mounted)
        await showInfo(
          context,
          title: context.l10n.authFailed,
          message: context.l10n.authFailedMessage,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => VoyagePage(
    background: widget.kind == AuthKind.register
        ? 'assets/art/register_full_scene.webp'
        : 'assets/art/auth_full_scene.webp',
    heroSpace: widget.kind == AuthKind.register ? 24 : 62,
    logoHeight: 86,
    child: Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xFFD8BE91)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xFF0B78B7), width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xFFB72D28)),
          ),
        ),
      ),
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VoyagePanel(
              emblem: widget.kind == AuthKind.reset
                  ? Icons.lock_reset_rounded
                  : Icons.anchor_rounded,
              padding: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.kind == AuthKind.reset
                        ? context.l10n.resetSubtitle
                        : context.l10n.authSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  if (widget.kind == AuthKind.register)
                    AppTextField(
                      label: context.l10n.username,
                      controller: _name,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (value) =>
                          context.l10n.formError(FormRules.name(value)),
                    ),
                  AppTextField(
                    label: context.l10n.email,
                    controller: _email,
                    prefixIcon: Icons.mail_outline_rounded,
                    validator: (value) =>
                        context.l10n.formError(FormRules.email(value)),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  if (widget.kind != AuthKind.reset)
                    AppTextField(
                      label: context.l10n.password,
                      controller: _password,
                      prefixIcon: Icons.lock_outline_rounded,
                      validator: (value) =>
                          context.l10n.formError(FormRules.password(value)),
                      password: true,
                    ),
                  if (widget.kind == AuthKind.register)
                    AppTextField(
                      label: context.l10n.confirmPassword,
                      controller: _confirmation,
                      prefixIcon: Icons.lock_outline_rounded,
                      password: true,
                      validator: (value) => context.l10n.formError(
                        FormRules.confirmation(value, _password.text),
                      ),
                    ),
                  PrimaryButton(
                    label: widget.kind == AuthKind.reset
                        ? context.l10n.sendReset
                        : _title,
                    onPressed: widget.service.isAvailable && !_busy
                        ? _submit
                        : null,
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: LoadingIndicator(),
                    ),
                  const SizedBox(height: 14),
                  SecondaryButton(
                    label: context.l10n.continueGuest,
                    icon: Icons.person_outline_rounded,
                    onPressed: () => runLocalAction(context, widget.onGuest),
                  ),
                  if (widget.kind == AuthKind.login) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: [
                        TextButton(
                          onPressed: () =>
                              Navigator.pushNamed(context, '/reset'),
                          child: Text(context.l10n.forgotPassword),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pushReplacementNamed(
                            context,
                            '/register',
                          ),
                          child: Text(context.l10n.createAccount),
                        ),
                      ],
                    ),
                  ],
                  if (widget.kind == AuthKind.register)
                    TextButton(
                      onPressed: () =>
                          Navigator.pushReplacementNamed(context, '/login'),
                      child: Text(
                        context.l10n.alreadyAccount,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: 8),
                  LandingNote(
                    widget.service.isAvailable
                        ? context.l10n.onlinePrivateNotice
                        : context.l10n.accountSoon,
                  ),
                  const SizedBox(height: 6),
                  if (!widget.service.isAvailable)
                    Text(
                      context.l10n.authNotice,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, height: 1.3),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
