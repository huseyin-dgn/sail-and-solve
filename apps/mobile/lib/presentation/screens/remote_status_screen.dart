// Match existing Material compatibility imports.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/remote_config_controller.dart';
import '../app_scope.dart';
import '../widgets/harbor_support_page.dart';

class RemoteStatusScreen extends StatelessWidget {
  const RemoteStatusScreen({required this.controller, super.key});
  final RemoteConfigController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return c == null
        ? _body(context)
        : ListenableBuilder(
            listenable: c,
            builder: (context, _) => _body(context),
          );
  }

  Widget _body(BuildContext context) {
    final config = AppScope.of(context).remoteConfig;
    final c = controller;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    String t(String turkish, String english) => tr ? turkish : english;
    final announcement = config.announcement(tr ? 'tr' : 'en');
    const build = int.fromEnvironment('APP_BUILD_NUMBER', defaultValue: 1);
    return HarborSupportPage(
      title: t('Hizmet durumu', 'Service status'),
      icon: Icons.info_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HarborSupportPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HarborSupportHeading(
                  t('Yapılandırma', 'Configuration'),
                  icon: Icons.tune_rounded,
                ),
                const SizedBox(height: 12),
                Text(
                  config.revision == 0
                      ? t(
                          'Yerel varsayılanlar kullanılıyor.',
                          'Using bundled defaults.',
                        )
                      : t(
                          'Yayınlanmış sürüm: ${config.revision}',
                          'Published revision: ${config.revision}',
                        ),
                ),
                if (config.maintenance) ...[
                  const SizedBox(height: 12),
                  Text(
                    t(
                      'Yeni çevrimiçi işlemler bakım nedeniyle duraklatıldı. Mevcut haklar ve çevrimdışı oyun korunur.',
                      'New online operations are paused. Existing rights and offline play remain available.',
                    ),
                  ),
                ],
                if (config.minimumBuild > build) ...[
                  const SizedBox(height: 12),
                  Text(
                    t(
                      'Daha yeni uygulama sürümü öneriliyor.',
                      'A newer application build is recommended.',
                    ),
                  ),
                ],
                if (announcement.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(announcement),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          HarborSupportPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HarborSupportHeading(
                  t('Hizmet politikaları', 'Service policies'),
                  icon: Icons.shield_outlined,
                ),
                const SizedBox(height: 12),
                for (final entry in {
                  'ranked': t('Yeni sıralamalı oyun', 'New ranked run'),
                  'social': t(
                    'Yeni arkadaşlık işlemleri',
                    'New social requests',
                  ),
                  'store': t('Yeni mağaza işlemleri', 'New store intents'),
                  'push': t('Uzak bildirimler', 'Remote push'),
                }.entries)
                  _PolicyStatusRow(
                    title: entry.value,
                    allowed: config.allows(entry.key),
                    status: config.allows(entry.key)
                        ? t('Politika açık', 'Allowed by policy')
                        : t('Duraklatıldı', 'Paused'),
                    icon: switch (entry.key) {
                      'ranked' => Icons.emoji_events_outlined,
                      'social' => Icons.people_outline_rounded,
                      'store' => Icons.shopping_bag_outlined,
                      _ => Icons.notifications_outlined,
                    },
                  ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'Gerçek sağlayıcı ve hesap kullanılabilirliği ayrıca doğrulanır.',
                    'Actual provider and account availability is checked separately.',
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
                  t('İçerik ve güncellemeler', 'Content and updates'),
                  icon: Icons.sync_rounded,
                ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'Günlük görev hedef sayısı: ${config.dailyCount} (sonraki gün)',
                    'Daily mission target count: ${config.dailyCount} (next period)',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  t(
                    'Gösterilen beta içerik: ${config.betaVisible}',
                    'Visible beta content: ${config.betaVisible}',
                  ),
                ),
                if (c != null) ...[
                  if (c.busy) ...[
                    const SizedBox(height: 12),
                    if (MediaQuery.disableAnimationsOf(context))
                      Text(t('Yenileniyor…', 'Refreshing…'))
                    else
                      const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: c.busy ? null : () => c.refresh(force: true),
                    child: Text(
                      t('Yapılandırmayı yenile', 'Refresh configuration'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (c.unavailable)
                    Text(
                      t(
                        'Sunucuya ulaşılamadı veya yapılandırma geçersiz.',
                        'Configuration unavailable or invalid.',
                      ),
                    ),
                  Text(
                    t(
                      'Yenilemeler arasında en az 15 saniye beklenir.',
                      'Manual refreshes are limited to once per 15 seconds.',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Policy permission is not proof of service availability. Keep the actual
/// policy label, and let it wrap instead of squeezing it into a trailing cell.
class _PolicyStatusRow extends StatelessWidget {
  const _PolicyStatusRow({
    required this.title,
    required this.status,
    required this.allowed,
    required this.icon,
  });

  final String title, status;
  final bool allowed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HarborSupportColors.sea,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6D6453)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: HarborSupportColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status,
                    style: TextStyle(
                      color: allowed
                          ? HarborSupportColors.gold
                          : HarborSupportColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              allowed ? Icons.check_circle_outline : Icons.pause_circle_outline,
              color: allowed
                  ? HarborSupportColors.gold
                  : HarborSupportColors.muted,
            ),
          ],
        ),
      ),
    ),
  );
}
