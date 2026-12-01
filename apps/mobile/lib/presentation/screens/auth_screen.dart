// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/auth_service.dart';
import '../../application/form_rules.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/harbor_illustration.dart';
import '../widgets/local_actions.dart';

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
      // A real provider must also supply account-session handling in a later phase.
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
  Widget build(BuildContext context) => AppScreen(
    calm: true,
    child: Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HarborIllustration(
            height: 120,
            view: widget.kind == AuthKind.reset
                ? HarborView.route
                : HarborView.ship,
          ),
          ScreenHeading(
            _title,
            subtitle: widget.kind == AuthKind.reset
                ? context.l10n.resetSubtitle
                : context.l10n.authSubtitle,
          ),
          SecondaryButton(
            label: context.l10n.continueGuest,
            onPressed: () => runLocalAction(context, widget.onGuest),
          ),
          const SizedBox(height: 20),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.kind == AuthKind.register)
                  AppTextField(
                    label: context.l10n.username,
                    controller: _name,
                    validator: (value) =>
                        context.l10n.formError(FormRules.name(value)),
                  ),
                AppTextField(
                  label: context.l10n.email,
                  controller: _email,
                  validator: (value) =>
                      context.l10n.formError(FormRules.email(value)),
                  keyboardType: TextInputType.emailAddress,
                ),
                if (widget.kind != AuthKind.reset)
                  AppTextField(
                    label: context.l10n.password,
                    controller: _password,
                    validator: (value) =>
                        context.l10n.formError(FormRules.password(value)),
                    password: true,
                  ),
                if (widget.kind == AuthKind.register)
                  AppTextField(
                    label: context.l10n.confirmPassword,
                    controller: _confirmation,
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
                    padding: const EdgeInsets.all(16),
                    child: const LoadingIndicator(),
                  ),
                const SizedBox(height: 18),
                Text(
                  context.l10n.accountSoon,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(context.l10n.authNotice),
              ],
            ),
          ),
          if (widget.kind == AuthKind.login) ...[
            TextButton(
              onPressed: () => Navigator.pushNamed(context, '/reset'),
              child: Text(context.l10n.forgotPassword),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, '/register'),
              child: Text(context.l10n.createAccount),
            ),
          ],
          if (widget.kind == AuthKind.register)
            TextButton(
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, '/login'),
              child: Text(context.l10n.alreadyAccount),
            ),
        ],
      ),
    ),
  );
}
