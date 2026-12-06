// Match existing Material compatibility imports.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/remote_config_controller.dart';
import '../app_scope.dart';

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
    return Scaffold(
      appBar: AppBar(title: Text(t('Hizmet durumu', 'Service status'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
          if (config.maintenance)
            Text(
              t(
                'Yeni çevrimiçi işlemler bakım nedeniyle duraklatıldı. Mevcut haklar ve çevrimdışı oyun korunur.',
                'New online operations are paused. Existing rights and offline play remain available.',
              ),
            ),
          if (config.minimumBuild > build)
            Text(
              t(
                'Daha yeni uygulama sürümü öneriliyor.',
                'A newer application build is recommended.',
              ),
            ),
          if (announcement.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(announcement),
              ),
            ),
          for (final entry in {
            'ranked': t('Yeni sıralamalı oyun', 'New ranked run'),
            'social': t('Yeni arkadaşlık işlemleri', 'New social requests'),
            'store': t('Yeni mağaza işlemleri', 'New store intents'),
            'push': t('Uzak bildirimler', 'Remote push'),
          }.entries)
            ListTile(
              title: Text(entry.value),
              trailing: Text(
                config.allows(entry.key)
                    ? t('Politika açık', 'Allowed by policy')
                    : t('Duraklatıldı', 'Paused'),
              ),
            ),
          Text(
            t(
              'Gerçek sağlayıcı ve hesap kullanılabilirliği ayrıca doğrulanır.',
              'Actual provider and account availability is checked separately.',
            ),
          ),
          Text(
            t(
              'Günlük görev hedef sayısı: ${config.dailyCount} (sonraki gün)',
              'Daily mission target count: ${config.dailyCount} (next period)',
            ),
          ),
          Text(
            t(
              'Gösterilen beta içerik: ${config.betaVisible}',
              'Visible beta content: ${config.betaVisible}',
            ),
          ),
          if (c != null) ...[
            if (c.busy) const LinearProgressIndicator(),
            TextButton(
              onPressed: c.busy ? null : () => c.refresh(force: true),
              child: Text(t('Yapılandırmayı yenile', 'Refresh configuration')),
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
    );
  }
}
