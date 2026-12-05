import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../application/reminder_preferences.dart';

abstract interface class NotificationPlatform {
  bool get supported;
  bool get pushConfigured;
  Future<bool> permission({required bool request});
  Future<void> replaceReminders(List<ReminderSlot> slots, String language);
  Future<String?> pushToken();
  Stream<String> get tokenChanges;
  Future<void> deletePushToken();
}

/// No permission prompt or Firebase initialization on normal startup. The
/// application calls pushToken only after explicit session-bound consent.
final class NativeNotifications implements NotificationPlatform {
  final _local = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  FirebaseMessaging? _messaging;
  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  static const _project = String.fromEnvironment('FCM_PROJECT_ID');
  static const _sender = String.fromEnvironment('FCM_SENDER_ID');
  String get _appId => _ios
      ? const String.fromEnvironment('FCM_IOS_APP_ID')
      : const String.fromEnvironment('FCM_ANDROID_APP_ID');
  String get _apiKey => _ios
      ? const String.fromEnvironment('FCM_IOS_API_KEY')
      : const String.fromEnvironment('FCM_ANDROID_API_KEY');
  @override
  bool get pushConfigured =>
      supported &&
      const bool.fromEnvironment('FCM_CLIENT_ENABLED') &&
      [_project, _sender, _appId, _apiKey].every((s) => s.isNotEmpty);

  Future<void> _initLocal() async {
    if (_initialized || !supported) return;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          defaultPresentAlert: false,
          defaultPresentBadge: false,
          defaultPresentSound: false,
          defaultPresentBanner: false,
          defaultPresentList: false,
        ),
      ),
    );
    _initialized = true;
  }

  @override
  Future<bool> permission({required bool request}) async {
    if (!supported) return false;
    await _initLocal();
    if (_ios) {
      final p = _local
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (request)
        await p?.requestPermissions(alert: true, sound: false, badge: false);
      final status = await p?.checkPermissions();
      return status?.isEnabled == true && status?.isAlertEnabled == true;
    }
    final p = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (request) await p?.requestNotificationsPermission();
    return await p?.areNotificationsEnabled() == true;
  }

  @override
  Future<void> replaceReminders(
    List<ReminderSlot> slots,
    String language,
  ) async {
    if (!supported) return;
    await _initLocal();
    // Cancel only GC-38's reserved local IDs. Never touch other SDK notifications.
    for (var id = 38001; id <= 38007; id++) {
      await _local.cancel(id: id);
    }
    for (final slot in slots) {
      final tr = language == 'tr';
      final body = switch (slot.kind) {
        ReminderKind.daily =>
          tr ? 'Günlük görevlerini kontrol et.' : 'Check your daily missions.',
        ReminderKind.rewards =>
          tr ? 'Ödüllerini kontrol et.' : 'Check your rewards.',
        ReminderKind.combined =>
          tr
              ? 'Günlük görevlerini ve ödüllerini kontrol et.'
              : 'Check your daily missions and rewards.',
      };
      if (!slot.at.isAfter(DateTime.now())) continue;
      await _local.zonedSchedule(
        id: slot.id,
        title: 'Sail & Solve',
        body: body,
        scheduledDate: tz.TZDateTime.from(slot.at, tz.UTC),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'sail_reminders',
            'Sail & Solve reminders',
            channelDescription: 'Optional daily and reward reminders',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: false,
            enableVibration: false,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: false,
            presentBadge: false,
            presentSound: false,
            presentBanner: false,
            presentList: false,
          ),
        ),
      );
    }
  }

  Future<FirebaseMessaging> _firebase() async {
    if (!pushConfigured) throw StateError('Push unavailable');
    if (_messaging != null) return _messaging!;
    // App-specific public Firebase configuration only; never use service keys.
    final app = Firebase.apps.isEmpty
        ? await Firebase.initializeApp(
            options: FirebaseOptions(
              apiKey: _apiKey,
              appId: _appId,
              messagingSenderId: _sender,
              projectId: _project,
              iosBundleId: _ios
                  ? const String.fromEnvironment('FCM_IOS_BUNDLE_ID')
                  : null,
            ),
          )
        : Firebase.app();
    if (app.options.projectId != _project || app.options.appId != _appId) {
      throw StateError('Firebase project mismatch');
    }
    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(false);
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'sail_activity',
        'Sail & Solve activity',
        description: 'Optional friend activity',
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
      ),
    );
    _messaging = messaging;
    return messaging;
  }

  @override
  Future<String?> pushToken() async {
    if (!pushConfigured || !await permission(request: false)) return null;
    final messaging = await _firebase();
    if (_ios) {
      // Permission was already granted; this also establishes APNs registration.
      // Do not poll for a token: the next explicit refresh/resume can retry.
      await messaging.requestPermission(
        alert: true,
        badge: false,
        sound: false,
      );
      if (await messaging.getAPNSToken() == null) return null;
    }
    // HTTP v1 message.token uses registration tokens, not the new FID target.
    // The pinned SDK still supports this documented compatibility API.
    // ignore: deprecated_member_use
    return messaging.getToken();
  }

  @override
  Stream<String> get tokenChanges =>
      // ignore: deprecated_member_use
      _messaging?.onTokenRefresh ?? const Stream.empty();

  @override
  Future<void> deletePushToken() async {
    if (!pushConfigured) return;
    // Cleanup after prior explicit consent may initialize the configured SDK,
    // but never requests permission or generates a replacement token.
    final messaging = await _firebase();
    await messaging.setAutoInitEnabled(false);
    // Revoke the same HTTP v1 token type obtained above.
    // ignore: deprecated_member_use
    await messaging.deleteToken();
  }
}
