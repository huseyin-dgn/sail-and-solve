// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/tutorial_controller.dart';
import '../app_scope.dart';
import '../localization.dart';

/// Minimal access to persisted tutorial state; visual guides can replace this
/// projection without gaining any authority over gameplay or rewards.
class TutorialHelpSection extends StatefulWidget {
  const TutorialHelpSection({super.key});
  @override
  State<TutorialHelpSection> createState() => _TutorialHelpSectionState();
}

class _TutorialHelpSectionState extends State<TutorialHelpSection> {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context),
        tr = Localizations.localeOf(context).languageCode == 'tr';
    if (app.journeyOwnerKey == null) return const SizedBox.shrink();
    try {
      app.tutorials;
    } catch (_) {
      return Text(context.l10n.progressSaveError);
    }
    final titles = tr
        ? [
            'İlk adımlar',
            'Future Move',
            'Consequence',
            'Linked Cargo',
            'Cargo Balance',
            'Cargo Transformation',
          ]
        : [
            'First steps',
            'Future Move',
            'Consequence',
            'Linked Cargo',
            'Cargo Balance',
            'Cargo Transformation',
          ];
    return ExpansionTile(
      key: const ValueKey('help-tutorials'),
      title: Text(tr ? 'Eğitimler' : 'Tutorials'),
      children: [
        for (final topic in TutorialTopic.values)
          ListTile(
            title: Text(titles[topic.index]),
            trailing: app.tutorials.forTopic(topic).completedOnce
                ? const Icon(Icons.check)
                : null,
            onTap: () async {
              final controller = TutorialController(app: app, topic: topic);
              try {
                await showDialog<void>(
                  context: context,
                  builder: (_) => _TutorialDialog(
                    controller: controller,
                    title: titles[topic.index],
                    tr: tr,
                  ),
                );
              } finally {
                controller.dispose();
              }
              if (mounted) setState(() {});
            },
          ),
      ],
    );
  }
}

class _TutorialDialog extends StatefulWidget {
  const _TutorialDialog({
    required this.controller,
    required this.title,
    required this.tr,
  });
  final TutorialController controller;
  final String title;
  final bool tr;
  @override
  State<_TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<_TutorialDialog> {
  bool failed = false;
  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller, tr = widget.tr;
      if (!c.validOwner)
        return AlertDialog(content: Text(context.l10n.progressSaveError));
      final p = c.progress;
      final descriptions = tr
          ? const [
              [
                'Uygun bir konteyner seçerek erişilebilir hedeflerini incele.',
                'Konteyneri uygun gemiye gönder; oyun motoru eşleşmeyi doğrular.',
                'Yardım menüsünden mevcut hakları incele. Bu rehber ana oyun kaydını değiştirmez.',
              ],
              [
                'Gelecek hamleyi planlamadan önce erişim koşullarını incele.',
                'Planlanan hamlenin sonucunu oyun içindeki bekleme ve çözülme adımlarında izle.',
              ],
              [
                'Hamlenin tetikleyeceği sonuçları incele.',
                'Sonucun etkisini bir sonraki kararında hesaba kat.',
              ],
              [
                'Bağlı konteyner grubunu ve ortak hedef seçeneklerini incele.',
                'Grubun aktarımını mevcut oyun kurallarına göre yap.',
              ],
              [
                'Geminin denge koşullarını incele.',
                'Yük aktarırken geminin denge koşullarını koru.',
              ],
              [
                'Konteynerin dönüşüm koşulunu incele.',
                'Dönüşümden sonra yeni yükün uygun hedeflerini yeniden kontrol et.',
              ],
            ]
          : const [
              [
                'Select cargo to inspect its accessible destinations.',
                'Send cargo to a suitable ship; the engine validates the match.',
                'Inspect available rights in the help menu. This guide does not change your main game save.',
              ],
              [
                'Inspect access conditions before scheduling a future move.',
                'Follow the scheduled move through the waiting and resolution steps in gameplay.',
              ],
              [
                'Inspect the consequences triggered by a move.',
                'Account for their effects in your next decision.',
              ],
              [
                'Inspect the linked cargo group and its common destinations.',
                'Transfer the group using the existing game rules.',
              ],
              [
                'Inspect the ship balance requirements.',
                'Preserve those requirements when transferring cargo.',
              ],
              [
                'Inspect the cargo transformation condition.',
                'Check the new cargo destinations again after transformation.',
              ],
            ];
      return AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${p.step + 1}/${c.definition.steps.length}'),
            Text(descriptions[c.topic.index][p.step]),
            if (p.status == TutorialStatus.completed)
              Text(tr ? 'Tamamlandı' : 'Completed'),
            if (failed) Text(context.l10n.progressSaveError),
          ],
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : () => Navigator.pop(context),
            child: Text(tr ? 'Kapat' : 'Close'),
          ),
          if (p.status == TutorialStatus.inProgress) ...[
            TextButton(
              onPressed: c.busy ? null : () => run(c.skip),
              child: Text(tr ? 'Atla' : 'Skip'),
            ),
            TextButton(
              key: const ValueKey('tutorial-next'),
              onPressed: c.busy ? null : () => run(c.next),
              child: Text(tr ? 'İleri' : 'Next'),
            ),
          ] else
            TextButton(
              key: const ValueKey('tutorial-start'),
              onPressed: c.busy
                  ? null
                  : () => run(
                      () =>
                          c.start(replay: p.status == TutorialStatus.completed),
                    ),
              child: Text(
                p.status == TutorialStatus.completed
                    ? (tr ? 'Tekrar göster' : 'Replay')
                    : (tr ? 'Başlat / Sürdür' : 'Start / Resume'),
              ),
            ),
        ],
      );
    },
  );
}
