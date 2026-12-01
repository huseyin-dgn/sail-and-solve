// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'components.dart';

Future<bool> confirmLocalAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Onayla',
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
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirm),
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
        title: 'Değişiklik kaydedilemedi',
        message: 'Yerel depolamaya ulaşılamadı. Veriler değiştirilmedi. Lütfen tekrar deneyin.',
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
        title: 'Oturumu kapat?',
        message: 'Karşılama ekranına döneceksin. Yerel profilin ve tercihlerin korunacak.',
        confirm: 'Oturumu kapat',
      ) &&
      context.mounted) {
    await runLocalAction(context, logout);
  }
}

void returnToMenu(BuildContext context) =>
    Navigator.of(context).pushNamedAndRemoveUntil('/menu', (_) => false);
