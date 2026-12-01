import 'package:flutter/widgets.dart';

import '../application/app_session.dart';

class AppScope extends InheritedNotifier<AppSession> {
  const AppScope({required AppSession session, required super.child, super.key})
    : super(notifier: session);
  static AppSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
