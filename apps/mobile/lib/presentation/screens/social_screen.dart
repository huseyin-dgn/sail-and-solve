// Match the existing screens until the app's Material migration.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/social_controller.dart';
import '../../infrastructure/game_api_client.dart';
import '../../infrastructure/supabase_account.dart';

class SocialScreen extends StatefulWidget {
  const SocialScreen({required this.account, this.transport, super.key});
  final SupabaseAccount account;
  final RankedTransport? transport;
  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  late final GameApiClient api;
  late final SocialController controller;
  late final String? owner;
  late final int epoch;
  final code = TextEditingController();
  bool get eligible =>
      widget.account.online &&
      widget.account.identity?.rankedEligible == true &&
      widget.account.identity?.id == owner &&
      widget.account.sessionEpoch == epoch &&
      (widget.transport != null || api.configured);
  String t(String tr, String en) =>
      Localizations.localeOf(context).languageCode == 'tr' ? tr : en;

  @override
  void initState() {
    super.initState();
    owner = widget.account.identity?.id;
    epoch = widget.account.sessionEpoch;
    api = GameApiClient(widget.account);
    controller = SocialController(
      transport: widget.transport ?? api,
      authorized: () => eligible,
    );
    widget.account.addListener(_accountChanged);
    controller.addListener(_changed);
    // No polling or persistent cache. One owner-bound fetch on entry.
    controller.refresh();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _accountChanged() {
    if (!eligible) {
      code.clear();
      controller.invalidate();
    }
    _changed();
  }

  @override
  void dispose() {
    widget.account.removeListener(_accountChanged);
    controller.removeListener(_changed);
    controller.dispose();
    api.close();
    code.dispose();
    super.dispose();
  }

  Future<void> confirm(String action, String message, [String? target]) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('Vazgeç', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Onayla', 'Confirm')),
          ),
        ],
      ),
    );
    if (ok == true && mounted && eligible) await controller.act(action, target);
  }

  String errorText(String? error) => switch (error) {
    'config_paused' => t(
      'Yeni sosyal işlemler geçici olarak duraklatıldı.',
      'New social operations are temporarily paused.',
    ),
    'operation_limit' => t(
      'Sosyal işlem kapasitesi dolu.',
      'Social capacity reached.',
    ),
    'rate_limited' => t(
      'Çok fazla istek. Daha sonra tekrar dene.',
      'Too many requests. Try again later.',
    ),
    'social_unavailable' => t(
      'Davet veya işlem artık kullanılamıyor.',
      'Invitation or action unavailable.',
    ),
    _ => t(
      'İşlem tamamlanamadı. Yenileyip tekrar kontrol et.',
      'Action failed. Refresh and check again.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final data = controller.data;
    final enabled = data?['enabled'] == true;
    final active = eligible && !controller.busy;
    final invitation = data?['inviteCode'] as String?;
    List<Map> rows(String key) =>
        (data?[key] as List? ?? const []).whereType<Map>().toList();
    return Scaffold(
      appBar: AppBar(title: Text(t('Arkadaşlar', 'Friends'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!eligible)
            Text(
              t(
                'Doğrulanmış çevrimiçi hesap gerekli.',
                'A verified online account is required.',
              ),
            ),
          if (controller.busy) const LinearProgressIndicator(),
          if (controller.error != null) Text(errorText(controller.error)),
          TextButton(
            onPressed: active ? controller.refresh : null,
            child: Text(t('Yenile', 'Refresh')),
          ),
          if (eligible && data != null && !enabled) ...[
            Text(
              t(
                'Arkadaşlık isteğe bağlıdır. Yalnız davet kodunu paylaştığın kişiler seni ekleyebilir.',
                'Friends are optional. Only people with your invite code can add you.',
              ),
            ),
            FilledButton(
              onPressed: active ? () => controller.act('enable') : null,
              child: Text(t('Arkadaş sistemini aç', 'Enable friends')),
            ),
          ],
          if (eligible && enabled) ...[
            Text(
              t('Davet kodun', 'Your invite code'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (invitation != null) ...[
              SelectableText(invitation),
              TextButton(
                onPressed: active
                    ? () => Clipboard.setData(ClipboardData(text: invitation))
                    : null,
                child: Text(t('Kodu kopyala', 'Copy code')),
              ),
            ],
            TextButton(
              onPressed: active
                  ? () => confirm(
                      'rotate',
                      t(
                        'Eski kod geçersiz olacak.',
                        'The old code will stop working.',
                      ),
                    )
                  : null,
              child: Text(t('Kodu yenile', 'Rotate code')),
            ),
            TextField(
              controller: code,
              maxLength: 36,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: t('Arkadaş davet kodu', 'Friend invite code'),
              ),
            ),
            FilledButton(
              onPressed: active
                  ? () async {
                      final value = code.text.trim().toLowerCase();
                      await controller.act('send', value);
                      if (mounted && controller.error == null && eligible)
                        code.clear();
                    }
                  : null,
              child: Text(t('İstek gönder', 'Send request')),
            ),
            for (final section in ['incoming', 'outgoing', 'accepted']) ...[
              const Divider(),
              Text(switch (section) {
                'incoming' => t('Gelen istekler', 'Incoming requests'),
                'outgoing' => t('Giden istekler', 'Sent requests'),
                _ => t('Arkadaşlar', 'Friends'),
              }, style: Theme.of(context).textTheme.titleMedium),
              for (final row in rows(
                'connections',
              ).where((r) => r['state'] == section))
                ListTile(
                  title: Text('${row['name']}'),
                  subtitle: Wrap(
                    children: [
                      if (section == 'incoming') ...[
                        TextButton(
                          onPressed: active
                              ? () => controller.act(
                                  'accept',
                                  row['id'] as String,
                                )
                              : null,
                          child: Text(t('Kabul et', 'Accept')),
                        ),
                        TextButton(
                          onPressed: active
                              ? () => controller.act(
                                  'reject',
                                  row['id'] as String,
                                )
                              : null,
                          child: Text(t('Reddet', 'Decline')),
                        ),
                      ],
                      if (section == 'outgoing')
                        TextButton(
                          onPressed: active
                              ? () => controller.act(
                                  'cancel',
                                  row['id'] as String,
                                )
                              : null,
                          child: Text(t('İptal et', 'Cancel')),
                        ),
                      if (section == 'accepted')
                        TextButton(
                          onPressed: active
                              ? () => confirm(
                                  'remove',
                                  t(
                                    'Arkadaşlığı kaldır?',
                                    'Remove friendship?',
                                  ),
                                  row['id'] as String,
                                )
                              : null,
                          child: Text(t('Kaldır', 'Remove')),
                        ),
                      TextButton(
                        onPressed: active
                            ? () => confirm(
                                'block',
                                t('Bu oyuncuyu engelle?', 'Block this player?'),
                                row['peer'] as String,
                              )
                            : null,
                        child: Text(t('Engelle', 'Block')),
                      ),
                    ],
                  ),
                ),
            ],
            const Divider(),
            Text(
              t('Arkadaş sıralaması', 'Friends leaderboard'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              t(
                'Yalnız doğrulanmış Ranked Endless skorları.',
                'Verified Ranked Endless scores only.',
              ),
            ),
            for (final row in rows('leaderboard'))
              ListTile(
                title: Text(
                  '${row['rank']}. ${row['own'] == true ? t('Sen', 'You') : row['name']}',
                ),
                trailing: Text('${row['score']}'),
              ),
            const Divider(),
            Text(
              t('Engellenenler', 'Blocked players'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final row in rows('blocked'))
              ListTile(
                title: Text('${row['name']}'),
                trailing: TextButton(
                  onPressed: active
                      ? () => controller.act('unblock', row['id'] as String)
                      : null,
                  child: Text(t('Engeli kaldır', 'Unblock')),
                ),
              ),
            TextButton(
              onPressed: active
                  ? () => confirm(
                      'disable',
                      t(
                        'Arkadaşlıklar ve davet kodun silinecek. Engeller korunur.',
                        'Friendships and your invite code will be deleted. Blocks are retained.',
                      ),
                    )
                  : null,
              child: Text(t('Arkadaş sistemini kapat', 'Disable friends')),
            ),
          ],
        ],
      ),
    );
  }
}
