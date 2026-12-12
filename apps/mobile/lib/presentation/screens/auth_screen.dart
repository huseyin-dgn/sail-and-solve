// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/auth_service.dart';
import '../../application/form_rules.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/local_actions.dart';
import '../widgets/premium_ui.dart';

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

  Future<void> _submit(BuildContext themedContext) async {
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
      if (mounted && themedContext.mounted)
        await showInfo(
          themedContext,
          title: _title,
          message: themedContext.l10n.onlineCheckAccount,
        );
    } catch (_) {
      if (mounted && themedContext.mounted)
        await showInfo(
          themedContext,
          title: themedContext.l10n.authFailed,
          message: themedContext.l10n.authFailedMessage,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Local theme: no changes to the welcome screen, gameplay or other routes.
  // Construct once rather than generating a color scheme on each keystroke.
  static final _theme = PremiumTheme.data.copyWith(
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PremiumPalette.panel,
      labelStyle: const TextStyle(color: Color(0xFFA7BAC8)),
      floatingLabelStyle: const TextStyle(color: PremiumPalette.gold),
      prefixIconColor: const Color(0xFFA7BAC8),
      suffixIconColor: const Color(0xFFA7BAC8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: _fieldBorder(const Color(0xFF627A8B)),
      enabledBorder: _fieldBorder(const Color(0xFF627A8B)),
      focusedBorder: _fieldBorder(PremiumPalette.gold, width: 2),
      errorBorder: _fieldBorder(const Color(0xFFFFA8A3)),
      focusedErrorBorder: _fieldBorder(const Color(0xFFFFA8A3), width: 2),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PremiumPalette.gold,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: PremiumPalette.text,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(48, 48),
      ),
    ),
  );

  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) => Theme(
    data: _theme,
    child: Builder(builder: _buildPage),
  );

  Widget _buildPage(BuildContext context) => Scaffold(
    key: const ValueKey('minimal-auth-page'),
    backgroundColor: PremiumPalette.background,
    resizeToAvoidBottomInset: true,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          // This short form must stay mounted even when the keyboard leaves a
          // very small viewport. Lazy slivers can detach all editable fields.
          child: SingleChildScrollView(
            key: const ValueKey('minimal-auth-scroll'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: context.l10n.back,
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                const Icon(
                  Icons.anchor_rounded,
                  color: PremiumPalette.gold,
                  size: 40,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Sail & Solve',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: PremiumPalette.text,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 24),
                Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _title,
                        style: const TextStyle(
                          color: PremiumPalette.text,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.kind == AuthKind.reset
                            ? context.l10n.resetSubtitle
                            : context.l10n.authSubtitle,
                        style: const TextStyle(
                          color: Color(0xFFA7BAC8),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 24),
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
                      if (widget.kind == AuthKind.login)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () =>
                                Navigator.pushNamed(context, '/reset'),
                            child: Text(context.l10n.forgotPassword),
                          ),
                        ),
                      FilledButton(
                        key: const ValueKey('minimal-auth-submit'),
                        onPressed: widget.service.isAvailable && !_busy
                            ? () => _submit(context)
                            : null,
                        child: Text(
                          widget.kind == AuthKind.reset
                              ? context.l10n.sendReset
                              : _title,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (_busy)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: LoadingIndicator(),
                        ),
                      if (widget.kind == AuthKind.login)
                        TextButton(
                          onPressed: () => Navigator.pushReplacementNamed(
                            context,
                            '/register',
                          ),
                          child: Text(context.l10n.createAccount),
                        ),
                      if (widget.kind == AuthKind.register)
                        TextButton(
                          onPressed: () =>
                              Navigator.pushReplacementNamed(context, '/login'),
                          child: Text(
                            context.l10n.alreadyAccount,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 12),
                      const Divider(color: Color(0xFF405363)),
                      TextButton(
                        onPressed: () =>
                            runLocalAction(context, widget.onGuest),
                        child: Text(
                          context.l10n.continueGuest,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Preserve accurate availability and privacy notices, but
                      // without the old illustrated panel or promotional card.
                      Text(
                        widget.service.isAvailable
                            ? context.l10n.onlinePrivateNotice
                            : context.l10n.authNotice,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFA7BAC8),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
