// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_content/remote_pack.dart';
import 'package:game_core/game_core.dart';

import '../../infrastructure/remote_content_repository.dart';
import '../app_scope.dart';
import '../localization.dart';
import 'journey_screens.dart';

class RemoteContentScreen extends StatefulWidget {
  const RemoteContentScreen({this.repository, super.key});
  final RemoteContentRepository? repository;
  @override
  State<RemoteContentScreen> createState() => _RemoteContentState();
}

class _RemoteContentState extends State<RemoteContentScreen> {
  late final RemoteContentRepository repo;
  List<RemoteContentItem> items = const [];
  RemotePack? selected;
  bool started = false, busy = false, unavailable = false, cacheWarning = false;
  String t(String tr, String en) =>
      Localizations.localeOf(context).languageCode == 'tr' ? tr : en;
  @override
  void initState() {
    super.initState();
    repo = widget.repository ?? RemoteContentRepository();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      refresh();
    }
  }

  Future<void> refresh() async {
    if (busy) return;
    final allowed = AppScope.of(context).remoteConfig.remoteContent;
    setState(() {
      busy = true;
      unavailable = false;
    });
    try {
      if (selected == null) {
        try {
          final cached = await repo.cached();
          if (mounted) selected = cached;
        } catch (_) {
          if (mounted) cacheWarning = true;
        }
      }
      if (!mounted) return;
      if (allowed && repo.configured) {
        final next = await repo.list();
        if (mounted) items = next;
      } else {
        items = const [];
      }
    } catch (_) {
      if (mounted) {
        unavailable = true;
        items = const [];
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(RemoteContentItem item) async {
    if (busy || !AppScope.of(context).remoteConfig.remoteContent) return;
    setState(() {
      busy = true;
      unavailable = false;
    });
    try {
      final value = await repo.open(item);
      if (!mounted) return;
      selected = value.pack;
      cacheWarning = !value.cached;
    } catch (_) {
      if (mounted) unavailable = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    if (widget.repository == null) repo.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context),
        allowed = app.remoteConfig.remoteContent,
        pack = selected;
    final campaign = pack?.content.campaign();
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Uzaktan içerikler', 'Remote content')),
        actions: [
          IconButton(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            t(
              'Paketler mevcut oyun motoruyla doğrulanır. Temel bölümler çevrimdışı kalır. Son indirilen paket cihazda saklanır; diğer paketlerin ilerlemesi silinmez.',
              'Packs are verified with the existing engine. Bundled levels stay offline. The latest downloaded pack is cached; progress for other packs is retained.',
            ),
          ),
          if (!allowed)
            Text(
              t(
                'Yeni paket indirmeleri duraklatıldı. İndirilmiş paket oynanabilir.',
                'New downloads are paused. A downloaded pack remains playable.',
              ),
            ),
          if (!repo.configured)
            Text(
              t(
                'İçerik sunucusu yapılandırılmadı.',
                'Content server is not configured.',
              ),
            ),
          if (unavailable) Text(context.l10n.loadFailure),
          if (cacheWarning)
            Text(
              t(
                'Çevrimdışı paket önbelleği doğrulanamadı veya kaydedilemedi.',
                'Offline pack cache could not be verified or saved.',
              ),
            ),
          if (busy) const LinearProgressIndicator(),
          if (allowed)
            for (final item in items)
              ListTile(
                title: Text(
                  t(
                    'Paket ${item.id.substring(0, 8)}',
                    'Pack ${item.id.substring(0, 8)}',
                  ),
                ),
                subtitle: Text(
                  t('${item.levels} bölüm', '${item.levels} levels'),
                ),
                trailing: TextButton(
                  onPressed: busy ? null : () => open(item),
                  child: Text(t('Aç / indir', 'Open / download')),
                ),
              ),
          if (pack != null && campaign != null && app.isGuest) ...[
            const Divider(),
            Text(
              t(
                'Açık paket ${pack.id.substring(0, 8)}',
                'Open pack ${pack.id.substring(0, 8)}',
              ),
            ),
            ..._levels(context, campaign, pack),
          ],
        ],
      ),
    );
  }

  List<Widget> _levels(
    BuildContext context,
    JourneyCampaign campaign,
    RemotePack pack,
  ) {
    // Use the exact immutable campaign object for progress validation. A bad
    // local save remains write-protected and is not replaced by an empty save.
    final app = AppScope.of(context);
    try {
      final progress = app.journeyProgress(campaign);
      final catalog = campaign;
      return [
        for (final level in catalog.levels)
          ListTile(
            title: Text('${context.l10n.betaLevel} ${level.order + 1}'),
            subtitle: Text('${progress.bestStars(level) ?? 0}/3'),
            enabled: catalog.unlocked(progress, level.id),
            onTap: catalog.unlocked(progress, level.id)
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => JourneyPlayScreen(
                        app: app,
                        levelId: level.id,
                        remotePack: pack.content,
                      ),
                    ),
                  )
                : null,
          ),
      ];
    } catch (_) {
      return [Text(context.l10n.loadFailure)];
    }
  }
}
