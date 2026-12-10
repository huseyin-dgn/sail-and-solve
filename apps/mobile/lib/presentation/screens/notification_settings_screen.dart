// Match the existing Material compatibility imports.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/notification_coordinator.dart';
import '../app_scope.dart';
import '../widgets/harbor_support_page.dart';

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({required this.service, super.key});
  final NotificationCoordinator? service;

  @override
  Widget build(BuildContext context) {
    final s = service;
    String t(String tr, String en) =>
        Localizations.localeOf(context).languageCode == 'tr' ? tr : en;
    return HarborSupportPage(
      title: t('Bildirimler', 'Notifications'),
      icon: Icons.notifications_outlined,
      child: s == null
          ? HarborSupportPanel(
              child: Text(
                t(
                  'Bu platformda bildirim yok.',
                  'Notifications unavailable on this platform.',
                ),
              ),
            )
          : ListenableBuilder(
              listenable: s,
              builder: (context, _) {
                final app = AppScope.of(context), p = app.preferences.reminders;
                String time(int minute) => TimeOfDay(
                  hour: minute ~/ 60,
                  minute: minute % 60,
                ).format(context);
                Future<void> choose(
                  int old,
                  Future<void> Function(int) save,
                ) async {
                  final pickerTheme = Theme.of(context).copyWith(
                    timePickerTheme: const TimePickerThemeData(
                      backgroundColor: HarborSupportColors.panel,
                      dialBackgroundColor: HarborSupportColors.sea,
                      dialHandColor: HarborSupportColors.gold,
                      entryModeIconColor: HarborSupportColors.gold,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(20)),
                        side: BorderSide(color: HarborSupportColors.gold),
                      ),
                    ),
                  );
                  final value = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
                    builder: (context, child) =>
                        Theme(data: pickerTheme, child: child!),
                  );
                  if (value != null && context.mounted)
                    await save(value.hour * 60 + value.minute);
                }

                String label(String code) => switch (code) {
                  'scheduled' => t(
                    'Hatırlatmalar planlandı',
                    'Reminders scheduled',
                  ),
                  'registered' => t(
                    'Sunucu kaydı onaylandı',
                    'Server registration confirmed',
                  ),
                  'permission_denied' => t(
                    'Sistem bildirimi izni gerekli.',
                    'System notification permission required.',
                  ),
                  'disable_pending' => t(
                    'Cihazda kapatıldı; sunucu iptali doğrulanamadı. Tekrar dene.',
                    'Disabled locally; server revocation unconfirmed. Try again.',
                  ),
                  'unsupported' => t(
                    'Bu platform veya yapılandırmada kullanılamıyor.',
                    'Unavailable on this platform or configuration.',
                  ),
                  'offline' => t(
                    'Çevrimiçi doğrulama gerekli.',
                    'Online verification required.',
                  ),
                  'off' => t('Kapalı', 'Off'),
                  _ => t(
                    'Bildirim işlemi doğrulanamadı.',
                    'Notification operation could not be verified.',
                  ),
                };
                final localEnabled =
                    s.platform.supported && s.localMarker != null && !s.busy;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (s.busy) ...[
                      if (MediaQuery.disableAnimationsOf(context))
                        Text(t('İşlem sürüyor…', 'Working…'))
                      else
                        const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                    ],
                    HarborSupportPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HarborSupportHeading(
                            t('Cihaz hatırlatmaları', 'Device reminders'),
                            icon: Icons.notifications_active_outlined,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            t(
                              'İsteğe bağlı cihaz hatırlatmaları. Ödül veya para vermez.',
                              'Optional device reminders. They never grant rewards or currency.',
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(t('Günlük görevler', 'Daily missions')),
                            value: s.localConsented && p.daily,
                            onChanged: localEnabled
                                ? (v) => s.setLocal(daily: v)
                                : null,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              t('Alınmamış ödüller', 'Unclaimed rewards'),
                            ),
                            value: s.localConsented && p.rewards,
                            onChanged: localEnabled
                                ? (v) => s.setLocal(rewards: v)
                                : null,
                          ),
                          const SizedBox(height: 8),
                          Text(label(s.localStatus)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    HarborSupportPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HarborSupportHeading(
                            t('Saat tercihleri', 'Time preferences'),
                            icon: Icons.schedule_rounded,
                          ),
                          const SizedBox(height: 10),
                          _ReminderTimeRow(
                            label: t('Hatırlatma saati', 'Reminder time'),
                            icon: Icons.schedule_rounded,
                            value: time(p.minute),
                            onTap: s.busy
                                ? null
                                : () => choose(
                                    p.minute,
                                    (v) => s.setTimes(minute: v),
                                  ),
                          ),
                          const SizedBox(height: 10),
                          _ReminderTimeRow(
                            label: t(
                              'Sessiz saat başlangıcı',
                              'Quiet hours start',
                            ),
                            icon: Icons.nightlight_round,
                            value: time(p.quietStart),
                            onTap: s.busy
                                ? null
                                : () => choose(
                                    p.quietStart,
                                    (v) => s.setTimes(quietStart: v),
                                  ),
                          ),
                          const SizedBox(height: 10),
                          _ReminderTimeRow(
                            label: t('Sessiz saat bitişi', 'Quiet hours end'),
                            icon: Icons.wb_sunny_outlined,
                            value: time(p.quietEnd),
                            onTap: s.busy
                                ? null
                                : () => choose(
                                    p.quietEnd,
                                    (v) => s.setTimes(quietEnd: v),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t(
                              'Saatler cihazın yerel saatine göredir. Başlangıç ve bitiş eşitse sessiz saat kapalıdır. Hatırlatma sessiz saat içindeyse ertelenir. Sistem teslimi geciktirebilir.',
                              'Times use the device clock. Equal quiet start/end disables quiet hours. A reminder in quiet hours is deferred. The OS can delay delivery.',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    HarborSupportPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HarborSupportHeading(
                            t(
                              'Arkadaş etkinliği bildirimleri',
                              'Friend activity notifications',
                            ),
                            icon: Icons.people_outline_rounded,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t(
                              'Yalnız isteğe bağlı, doğrulanmış hesaplar için. Kilit ekranında arkadaş adı veya hesap bilgisi gösterilmez. Sunucu gönderimi ve cihaz teslimi ayrı işlemlerdir.',
                              'Opt-in for verified accounts only. No friend names or account details on the lock screen. Server registration and device delivery are separate.',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(label(s.remoteStatus)),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: !s.busy && s.remoteEligible
                                ? s.enableRemote
                                : null,
                            child: Text(
                              s.remoteConsented
                                  ? t('Kaydı yenile', 'Renew registration')
                                  : t('Etkinleştir', 'Enable'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed:
                                !s.busy &&
                                    (s.remoteConsented ||
                                        s.remoteEligible ||
                                        p.pushSession != null)
                                ? s.disableRemote
                                : null,
                            child: Text(
                              t(
                                'Kapat / iptali doğrula',
                                'Disable / verify revocation',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: s.busy
                                ? null
                                : () => s.refresh(force: true),
                            child: Text(t('Durumu yenile', 'Refresh status')),
                          ),
                          if (s.error != null) Text(label(s.error!)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t(
                        'Yerel hatırlatmalar en fazla yedi gün planlanır. Uygulama yeniden açıldığında güncellenir. Push kaydı 48 saat sonra yenilenmezse sona erer.',
                        'Local reminders are scheduled up to seven days and updated when the app opens. Push registration expires after 48 hours unless renewed.',
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// A real button with the original callback, not an illustration of a clock.
/// The value can wrap below its label on compact or large-text screens.
class _ReminderTimeRow extends StatelessWidget {
  const _ReminderTimeRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      backgroundColor: HarborSupportColors.sea,
      foregroundColor: HarborSupportColors.text,
      side: const BorderSide(color: Color(0xFF6D6453)),
      minimumSize: const Size(48, 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Row(
      children: [
        Icon(icon, color: onTap == null ? null : HarborSupportColors.gold),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: onTap == null ? null : HarborSupportColors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}
