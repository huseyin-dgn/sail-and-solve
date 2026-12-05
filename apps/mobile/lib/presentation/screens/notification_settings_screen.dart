// Match the existing Material compatibility imports.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/notification_coordinator.dart';
import '../app_scope.dart';

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({required this.service, super.key});
  final NotificationCoordinator? service;

  @override
  Widget build(BuildContext context) {
    final s = service;
    String t(String tr, String en) =>
        Localizations.localeOf(context).languageCode == 'tr' ? tr : en;
    return Scaffold(
      appBar: AppBar(title: Text(t('Bildirimler', 'Notifications'))),
      body: s == null
          ? Center(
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
                  final value = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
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
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      t(
                        'İsteğe bağlı cihaz hatırlatmaları. Ödül veya para vermez.',
                        'Optional device reminders. They never grant rewards or currency.',
                      ),
                    ),
                    if (s.busy) const LinearProgressIndicator(),
                    SwitchListTile(
                      title: Text(t('Günlük görevler', 'Daily missions')),
                      value: s.localConsented && p.daily,
                      onChanged: localEnabled
                          ? (v) => s.setLocal(daily: v)
                          : null,
                    ),
                    SwitchListTile(
                      title: Text(t('Alınmamış ödüller', 'Unclaimed rewards')),
                      value: s.localConsented && p.rewards,
                      onChanged: localEnabled
                          ? (v) => s.setLocal(rewards: v)
                          : null,
                    ),
                    Text(label(s.localStatus)),
                    ListTile(
                      title: Text(t('Hatırlatma saati', 'Reminder time')),
                      trailing: Text(time(p.minute)),
                      onTap: s.busy
                          ? null
                          : () =>
                                choose(p.minute, (v) => s.setTimes(minute: v)),
                    ),
                    ListTile(
                      title: Text(
                        t('Sessiz saat başlangıcı', 'Quiet hours start'),
                      ),
                      trailing: Text(time(p.quietStart)),
                      onTap: s.busy
                          ? null
                          : () => choose(
                              p.quietStart,
                              (v) => s.setTimes(quietStart: v),
                            ),
                    ),
                    ListTile(
                      title: Text(t('Sessiz saat bitişi', 'Quiet hours end')),
                      trailing: Text(time(p.quietEnd)),
                      onTap: s.busy
                          ? null
                          : () => choose(
                              p.quietEnd,
                              (v) => s.setTimes(quietEnd: v),
                            ),
                    ),
                    Text(
                      t(
                        'Saatler cihazın yerel saatine göredir. Başlangıç ve bitiş eşitse sessiz saat kapalıdır. Hatırlatma sessiz saat içindeyse ertelenir. Sistem teslimi geciktirebilir.',
                        'Times use the device clock. Equal quiet start/end disables quiet hours. A reminder in quiet hours is deferred. The OS can delay delivery.',
                      ),
                    ),
                    const Divider(),
                    Text(
                      t(
                        'Arkadaş etkinliği bildirimleri',
                        'Friend activity notifications',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      t(
                        'Yalnız isteğe bağlı, doğrulanmış hesaplar için. Kilit ekranında arkadaş adı veya hesap bilgisi gösterilmez. Sunucu gönderimi ve cihaz teslimi ayrı işlemlerdir.',
                        'Opt-in for verified accounts only. No friend names or account details on the lock screen. Server registration and device delivery are separate.',
                      ),
                    ),
                    Text(label(s.remoteStatus)),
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
                    TextButton(
                      onPressed: s.busy ? null : () => s.refresh(force: true),
                      child: Text(t('Durumu yenile', 'Refresh status')),
                    ),
                    if (s.error != null) Text(label(s.error!)),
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
