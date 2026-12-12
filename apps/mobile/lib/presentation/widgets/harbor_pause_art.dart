// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_final_art.dart';
import 'harbor_stage.dart';

/// Shared Journey/Endless pause presentation; the arena owns the session.
class HarborPauseArt extends StatelessWidget {
  const HarborPauseArt({
    required this.tr,
    required this.exitLabel,
    required this.onResume,
    required this.onExit,
    this.onRestart,
    this.onEnd,
    this.busy = false,
    this.onSettings,
    this.onHelp,
    this.extras,
    this.titleKey,
    super.key,
  });

  final bool tr;
  final bool busy;
  final VoidCallback? onEnd;
  final String exitLabel;
  final VoidCallback? onResume, onRestart, onSettings, onHelp;
  final VoidCallback onExit;
  final Widget? extras;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 360),
    child: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const HarborPageLogo(height: 60),
          HarborFinalFrame(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Image.asset(
                    'assets/art/final_pause_emblem.webp',
                    width: 115,
                    height: 62,
                    fit: BoxFit.contain,
                    cacheWidth: 230,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.pause_circle_filled_rounded,
                      size: 56,
                      color: HarborFinalPalette.gold,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr ? 'Oyun duraklatıldı' : 'Game paused',
                  key: titleKey,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HarborFinalPalette.cream,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    height: 1.12,
                    shadows: [
                      Shadow(color: Color(0xAA001B2A), offset: Offset(0, 2)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Divider(
                        color: HarborFinalPalette.gold,
                        thickness: 2,
                        indent: 20,
                        endIndent: 8,
                      ),
                    ),
                    Icon(
                      Icons.anchor_rounded,
                      color: HarborFinalPalette.gold,
                      size: 24,
                    ),
                    Flexible(
                      child: Divider(
                        color: HarborFinalPalette.gold,
                        thickness: 2,
                        indent: 8,
                        endIndent: 20,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          HarborFinalFrame(
            colors: HarborFinalPalette.paper,
            radius: 26,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HarborFinalButton(
                  actionKey: const ValueKey('dense-resume'),
                  label: tr ? 'Devam et' : 'Resume',
                  icon: Icons.play_arrow_rounded,
                  colors: HarborFinalPalette.green,
                  onPressed: busy ? null : onResume,
                ),
                if (onRestart != null) ...[
                  const SizedBox(height: 8),
                  HarborFinalButton(
                    actionKey: const ValueKey('dense-restart'),
                    label: tr ? 'Yeniden başlat' : 'Restart',
                    icon: Icons.restart_alt_rounded,
                    onPressed: busy ? null : onRestart,
                  ),
                ],
                if (onSettings != null) ...[
                  const SizedBox(height: 8),
                  HarborFinalButton(
                    actionKey: const ValueKey('art13-settings'),
                    label: tr ? 'Ayarlar' : 'Settings',
                    icon: Icons.settings_rounded,
                    onPressed: busy ? null : onSettings,
                  ),
                ],
                if (onHelp != null) ...[
                  const SizedBox(height: 8),
                  HarborFinalButton(
                    actionKey: const ValueKey('art13-help'),
                    label: tr ? 'Nasıl oynanır?' : 'How to play?',
                    icon: Icons.menu_book_rounded,
                    onPressed: busy ? null : onHelp,
                  ),
                ],
                // Keep the optional API for other callers, but the normal
                // Journey and Endless pause views contain only real actions.
                if (extras != null) ...[
                  const Divider(color: Color(0xFFCBAB7C)),
                  DefaultTextStyle.merge(
                    style: const TextStyle(color: HarborFinalPalette.ink),
                    child: extras!,
                  ),
                ],
                if (onEnd != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    tr
                        ? 'Kaydet ve çık: Bu sefere sonra devam edebilirsin.'
                        : 'Save and exit: Resume this voyage later.',
                    style: const TextStyle(color: HarborFinalPalette.ink),
                  ),
                  const SizedBox(height: 8),
                  HarborFinalButton(
                    actionKey: const ValueKey('endless-end'),
                    label: tr ? 'Seferi bitir' : 'End run',
                    icon: Icons.flag_rounded,
                    colors: HarborFinalPalette.red,
                    onPressed: busy ? null : onEnd,
                  ),
                  Text(
                    tr
                        ? 'Seferi bitir: Sonuçları kaydeder ve seferi kapatır.'
                        : 'End run: Save the results and close this voyage.',
                    style: const TextStyle(color: HarborFinalPalette.ink),
                  ),
                ],
                const SizedBox(height: 12),
                HarborFinalButton(
                  actionKey: const ValueKey('dense-menu'),
                  label: exitLabel,
                  icon: Icons.exit_to_app_rounded,
                  colors: onEnd != null
                      ? HarborFinalPalette.blue
                      : HarborFinalPalette.red,
                  onPressed: busy ? null : onExit,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
