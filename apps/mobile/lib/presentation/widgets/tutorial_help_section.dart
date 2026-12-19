// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/tutorial_controller.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/prototype_l10n.dart';
import 'tutorial_step_art.dart';

/// Illustrated access to persisted tutorial state. The controller remains
/// the only owner of tutorial actions; this guide never settles gameplay.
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
    final TutorialProfile profile;
    try {
      profile = app.tutorials;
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
      leading: const Icon(Icons.menu_book_rounded, color: Color(0xFFE7BD70)),
      title: Text(tr ? 'Eğitimler' : 'Tutorials'),
      subtitle: Text(
        '${TutorialTopic.values.where((t) => profile.forTopic(t).completedOnce).length}/${TutorialTopic.values.length}',
      ),
      children: [
        ExpansionTile(
          key: const ValueKey('help-contextual-tutorials'),
          title: Text(tr ? 'Oyunda öğren' : 'Learn while playing'),
          children: [
            for (final lesson in ContextualLesson.values)
              ListTile(
                key: ValueKey('help-contextual-${lesson.id}'),
                title: Text(
                  PrototypeL10n(context).contextualLesson(lesson.id).mechanic,
                ),
                subtitle: Text(PrototypeL10n(context).tutorialReplay),
                trailing: const Icon(Icons.replay_rounded),
                onTap: () async {
                  try {
                    await app.recordContextualTutorial(
                      lesson.id,
                      TutorialStatus.inProgress,
                    );
                    if (context.mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(PrototypeL10n(context).tutorialReplay),
                        ),
                      );
                  } catch (_) {
                    if (context.mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.l10n.progressSaveError)),
                      );
                  }
                },
              ),
          ],
        ),
        for (final topic in TutorialTopic.values)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF103F58),
              foregroundColor: const Color(0xFFE7BD70),
              child: Icon(tutorialTopicIcon(topic)),
            ),
            title: Text(titles[topic.index]),
            subtitle: Text(switch (profile.forTopic(topic).status) {
              TutorialStatus.notStarted => tr ? 'Başlanmadı' : 'Not started',
              TutorialStatus.inProgress => tr ? 'Devam ediyor' : 'In progress',
              TutorialStatus.skipped => tr ? 'Atlandı' : 'Skipped',
              TutorialStatus.completed =>
                tr ? 'Eğitim tamamlandı' : 'Guide completed',
            }),
            trailing: profile.forTopic(topic).completedOnce
                ? const Icon(Icons.check)
                : null,
            onTap: () async {
              final controller = TutorialController(app: app, topic: topic);
              try {
                await showDialog<void>(
                  context: context,
                  barrierDismissible: false,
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
        backgroundColor: const Color(0xFFFFEED0),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE7B75C), width: 2),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        titlePadding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        title: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF9B642E), Color(0xFF673C1E)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE7B75C)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFFFEED0),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        content: SizedBox(
          width: 390,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // AlertDialog measures intrinsic size before laying out its
              // content. Give the illustration finite dimensions so its
              // LayoutBuilder is never queried for intrinsic measurements.
              Center(
                child: SizedBox(
                  width: 240,
                  height: 134,
                  child: TutorialStepArt(topic: c.topic, step: p.step),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${p.step + 1}/${c.definition.steps.length}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF123C55),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              TutorialStepProgress(
                step: p.step,
                count: c.definition.steps.length,
                completed: p.status == TutorialStatus.completed,
              ),
              const SizedBox(height: 10),
              Text(
                descriptions[c.topic.index][p.step],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF123C55),
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
              if (p.status == TutorialStatus.completed)
                Text(
                  tr ? 'Tamamlandı' : 'Completed',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF176840),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              if (failed)
                Text(
                  context.l10n.progressSaveError,
                  style: const TextStyle(color: Color(0xFFA0392E)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF123C55),
            ),
            onPressed: c.busy ? null : () => Navigator.pop(context),
            child: Text(tr ? 'Kapat' : 'Close'),
          ),
          if (p.status == TutorialStatus.inProgress) ...[
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF123C55),
              ),
              onPressed: c.busy ? null : () => run(c.skip),
              child: Text(tr ? 'Atla' : 'Skip'),
            ),
            TextButton(
              key: const ValueKey('tutorial-next'),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF176840),
                foregroundColor: Colors.white,
                disabledForegroundColor: const Color(0xFFB1BDB3),
              ),
              onPressed: c.busy ? null : () => run(c.next),
              child: Text(tr ? 'İleri' : 'Next'),
            ),
          ] else
            TextButton(
              key: const ValueKey('tutorial-start'),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF176840),
                foregroundColor: Colors.white,
                disabledForegroundColor: const Color(0xFFB1BDB3),
              ),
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
