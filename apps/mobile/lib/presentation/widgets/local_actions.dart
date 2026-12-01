// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';

import 'components.dart';

Future<bool> confirmLocalAction(
  BuildContext context, {
  required String title,
  required String message,
  String? confirm,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirm ?? context.l10n.confirm),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> runLocalAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (_) {
    if (context.mounted)
      await showInfo(
        context,
        title: context.l10n.saveFailed,
        message: context.l10n.saveFailedMessage,
      );
    return false;
  }
}

Future<void> confirmLogout(
  BuildContext context,
  Future<void> Function() logout,
) async {
  if (await confirmLocalAction(
        context,
        title: context.l10n.logoutTitle,
        message: context.l10n.logoutMessage,
        confirm: context.l10n.signOut,
      ) &&
      context.mounted) {
    await runLocalAction(context, logout);
  }
}

void returnToMenu(BuildContext context) =>
    Navigator.of(context).pushNamedAndRemoveUntil('/menu', (_) => false);
