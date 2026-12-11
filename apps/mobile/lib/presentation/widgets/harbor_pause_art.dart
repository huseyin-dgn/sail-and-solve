// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_stage.dart';

/// ART-13. The arena owns the pause state and all callbacks. This view does
/// not start timers, load scenery, or change the session on its own.
class HarborPauseArt extends StatelessWidget {
  const HarborPauseArt({
    required this.tr,
    required this.exitLabel,
    required this.onResume,
    required this.onExit,
    this.onRestart,
    this.onSettings,
    this.onHelp,
    this.extras,
    this.titleKey,
    super.key,
  });

  final bool tr;
  final String exitLabel;
  final VoidCallback? onResume, onRestart, onSettings, onHelp;
  final VoidCallback onExit;
  final Widget? extras;
  final Key? titleKey;

  static const _navy = Color(0xFF103F5C);
  static const _cream = Color(0xFFFFE9C5);
  static const _gold = Color(0xFFE9BC73);
  static const _ink = Color(0xFF163A50);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 360),
    child: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const HarborPageLogo(height: 48),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
            decoration: BoxDecoration(
              color: _navy,
              border: Border.all(color: _gold, width: 2),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF1D6686),
                    border: Border.all(color: _gold, width: 3),
                  ),
                  child: const Icon(
                    Icons.pause_rounded,
                    color: _cream,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr ? 'OYUN DURAKLATILDI' : 'GAME PAUSED',
                  key: titleKey,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _cream,
                    fontWeight: FontWeight.w900,
                    fontSize: 21,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 6),
                const Icon(Icons.anchor_rounded, color: _gold, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _gold, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x44061929), offset: Offset(0, 4)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PauseButton(
                  actionKey: const ValueKey('dense-resume'),
                  label: tr ? 'DEVAM ET' : 'RESUME',
                  icon: Icons.play_arrow_rounded,
                  color: const Color(0xFF167344),
                  onPressed: onResume,
                ),
                if (onRestart != null)
                  _PauseButton(
                    actionKey: const ValueKey('dense-restart'),
                    label: tr ? 'YENİDEN BAŞLAT' : 'RESTART',
                    icon: Icons.restart_alt_rounded,
                    onPressed: onRestart,
                  ),
                if (onSettings != null)
                  _PauseButton(
                    actionKey: const ValueKey('art13-settings'),
                    label: tr ? 'AYARLAR' : 'SETTINGS',
                    icon: Icons.settings_rounded,
                    onPressed: onSettings,
                  ),
                if (onHelp != null)
                  _PauseButton(
                    actionKey: const ValueKey('art13-help'),
                    label: tr ? 'NASIL OYNANIR?' : 'HOW TO PLAY?',
                    icon: Icons.menu_book_rounded,
                    onPressed: onHelp,
                  ),
                if (extras != null) ...[
                  const Divider(color: Color(0xFFCBAB7C)),
                  Theme(
                    data: Theme.of(context).copyWith(
                      textButtonTheme: TextButtonThemeData(
                        style: TextButton.styleFrom(
                          foregroundColor: _ink,
                          minimumSize: const Size(48, 48),
                        ),
                      ),
                    ),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: _ink),
                      child: extras!,
                    ),
                  ),
                  const Divider(color: Color(0xFFCBAB7C)),
                ],
                _PauseButton(
                  actionKey: const ValueKey('dense-menu'),
                  label: exitLabel,
                  icon: Icons.exit_to_app_rounded,
                  color: const Color(0xFFAA392F),
                  onPressed: onExit,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({
    required this.actionKey,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.color = HarborPauseArt._navy,
  });

  final Key actionKey;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: FilledButton(
      key: actionKey,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: HarborPauseArt._cream,
        disabledBackgroundColor: const Color(0xFF617783),
        disabledForegroundColor: HarborPauseArt._cream,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: HarborPauseArt._gold, width: 2),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      onPressed: onPressed,
      child: Row(
        children: [
          Icon(icon, size: 24),
          const SizedBox(width: 8),
          Expanded(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}
