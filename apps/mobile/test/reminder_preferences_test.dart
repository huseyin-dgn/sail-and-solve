import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/application/reminder_preferences.dart';

void main() {
  test(
    'legacy AppPreferences flags survive reminder migration and roundtrip',
    () {
      final legacy = <String, Object>{
        'music': false,
        'masterMute': true,
        'effects': false,
        'musicVolume': 0.3,
        'effectsVolume': 0.8,
        'vibration': false,
        'reduceAnimations': true,
        'language': 'english',
      };
      final p = AppPreferences.fromJson(legacy);
      for (final entry in legacy.entries) {
        expect(p.toJson()[entry.key], entry.value);
      }
      expect(p.reminders.daily, false);
      expect(p.reminders.rewards, false);
      expect(p.reminders.pushSession, isNull);
      final updated = p.copyWith(
        reminders: ReminderPreferences(daily: true, localOwner: 'a' * 64),
      );
      expect(
        AppPreferences.fromJson(updated.toJson()).toJson(),
        updated.toJson(),
      );
      for (final entry in legacy.entries) {
        expect(updated.toJson()[entry.key], entry.value);
      }
    },
  );
  test('old/corrupt preferences fail closed and digests are validated', () {
    final initial = ReminderPreferences.fromJson(null);
    expect(initial.daily, false);
    expect(initial.rewards, false);
    expect(initial.pushSession, isNull);
    final bad = ReminderPreferences.fromJson({
      'daily': true,
      'rewards': true,
      'localOwner': 'bad',
      'pushSession': 'bad',
      'minute': 2000,
    });
    expect(bad.daily, false);
    expect(bad.rewards, false);
    expect(bad.pushSession, isNull);
    expect(bad.minute, 1080);
    final digest = 'a' * 64;
    final p = ReminderPreferences(
      daily: true,
      localOwner: digest,
      pushSession: digest,
    );
    expect(ReminderPreferences.fromJson(p.toJson()).toJson(), p.toJson());
    expect(p.copyWith(clearPush: true).pushSession, isNull);
    expect(p.copyWith(clearLocal: true).daily, false);
  });
  test('seven future one-shot daily slots and combined reward only once', () {
    final now = DateTime(2026, 12, 5, 12);
    final slots = reminderPlan(
      const ReminderPreferences(daily: true, rewards: true),
      now,
      hasUnclaimed: true,
    );
    expect(slots.length, 7);
    expect(slots.map((s) => s.id).toSet().length, 7);
    expect(slots.first.kind, ReminderKind.combined);
    expect(slots.skip(1).every((s) => s.kind == ReminderKind.daily), true);
    expect(slots.every((s) => s.at.isAfter(now)), true);
    expect(slots.first.at, DateTime(2026, 12, 5, 18));
  });
  test('reward-only plan requires actual unclaimed reward, defers past quiet hours', () {
    const prefs = ReminderPreferences(rewards: true, minute: 23 * 60);
    final now = DateTime(2026, 12, 5, 7);
    expect(reminderPlan(prefs, now, hasUnclaimed: false), isEmpty);
    final slot = reminderPlan(prefs, now, hasUnclaimed: true).single;
    expect(slot.kind, ReminderKind.rewards);
    expect(slot.at, DateTime(2026, 12, 5, 8));
    expect(inQuietHours(23 * 60, 22 * 60, 8 * 60), true);
    expect(inQuietHours(8 * 60, 22 * 60, 8 * 60), false);
    expect(inQuietHours(23 * 60, 22 * 60, 22 * 60), false);
    final after = reminderPlan(
      prefs,
      DateTime(2026, 12, 5, 9),
      hasUnclaimed: true,
    ).single;
    expect(after.at, DateTime(2026, 12, 6, 8));
  });
}
