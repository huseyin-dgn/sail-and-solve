// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/local_actions.dart';
import '../widgets/voyage_page.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.onClearAll, super.key});
  final Future<void> Function() onClearAll;

  Future<void> _reset(
    BuildContext context,
    String title,
    String message,
    Future<void> Function() action,
  ) async {
    if (await confirmLocalAction(
          context,
          title: title,
          message: message,
          confirm: context.l10n.reset,
        ) &&
        context.mounted) {
      await runLocalAction(context, action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final prefs = session.preferences;
    void change(AppPreferences Function(AppPreferences) update) =>
        runLocalAction(context, () => session.updatePreferences(update));
    return VoyagePage(
      background: 'assets/art/voyage_full_scene.webp',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VoyagePanel(
            padding: 14,
            child: Column(
              children: [
                if (session.profile != null) ...[
                  ProfileAvatar(avatar: session.profile!.avatar, radius: 35),
                  const SizedBox(height: 8),
                  Text(
                    session.profile!.name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  SecondaryButton(
                    label: context.l10n.profileTitle,
                    icon: Icons.edit_rounded,
                    onPressed: () => Navigator.pushNamed(context, '/profile'),
                  ),
                  const SizedBox(height: 10),
                ],
                VoyageSectionTitle(
                  context.l10n.settings,
                  icon: Icons.settings_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.settingsSubtitle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          VoyagePanel(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoyageSectionTitle(
                  context.l10n.soundPreferences,
                  icon: Icons.volume_up_rounded,
                ),
                const SizedBox(height: 8),
                Text(context.l10n.soundNotice),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.l10n.masterMute),
                  value: prefs.masterMute,
                  onChanged: (v) => change((p) => p.copyWith(masterMute: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.music_note_rounded),
                  title: Text(context.l10n.music),
                  value: prefs.music,
                  onChanged: (v) => change((p) => p.copyWith(music: v)),
                ),
                _VolumeControl(
                  label: context.l10n.musicVolume,
                  value: prefs.musicVolume,
                  enabled: prefs.music,
                  onChanged: (v) => change((p) => p.copyWith(musicVolume: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.volume_up_rounded),
                  title: Text(context.l10n.effects),
                  value: prefs.effects,
                  onChanged: (v) => change((p) => p.copyWith(effects: v)),
                ),
                _VolumeControl(
                  label: context.l10n.effectsVolume,
                  value: prefs.effectsVolume,
                  enabled: prefs.effects,
                  onChanged: (v) => change((p) => p.copyWith(effectsVolume: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          VoyagePanel(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoyageSectionTitle(
                  context.l10n.controls,
                  icon: Icons.sports_esports_rounded,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.vibration_rounded),
                  title: Text(context.l10n.vibration),
                  value: prefs.vibration,
                  onChanged: (v) => change((p) => p.copyWith(vibration: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.animation),
                  title: Text(context.l10n.reduceAnimations),
                  value: prefs.reduceAnimations,
                  onChanged: (v) =>
                      change((p) => p.copyWith(reduceAnimations: v)),
                ),
                Text(context.l10n.systemMotionNotice),
              ],
            ),
          ),
          const SizedBox(height: 20),
          VoyagePanel(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoyageSectionTitle(
                  context.l10n.languagePreference,
                  icon: Icons.language_rounded,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<AppLanguage>(
                  initialValue: prefs.language,
                  isExpanded: true,
                  key: ValueKey(prefs.language),
                  decoration: InputDecoration(
                    labelText: context.l10n.preferredLanguage,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: AppLanguage.system,
                      child: Text(context.l10n.systemLanguage),
                    ),
                    DropdownMenuItem(
                      value: AppLanguage.turkish,
                      child: Text(context.l10n.languageTurkish),
                    ),
                    DropdownMenuItem(
                      value: AppLanguage.english,
                      child: Text(context.l10n.languageEnglish),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) change((p) => p.copyWith(language: v));
                  },
                ),
                const SizedBox(height: 12),
                Text(context.l10n.languageNotice),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (session.isGuest) ...[
            SecondaryButton(
              label: context.l10n.accountManagement,
              icon: Icons.manage_accounts_rounded,
              onPressed: () => Navigator.pushNamed(context, '/account'),
            ),
            const SizedBox(height: 12),
          ],
          SecondaryButton(
            label: Localizations.localeOf(context).languageCode == 'tr'
                ? 'Bildirimler'
                : 'Notifications',
            icon: Icons.notifications_outlined,
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: Localizations.localeOf(context).languageCode == 'tr'
                ? 'Hizmet durumu'
                : 'Service status',
            icon: Icons.info_outline_rounded,
            onPressed: () => Navigator.pushNamed(context, '/service-status'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.l10n.about,
            onPressed: () => Navigator.pushNamed(context, '/about'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.l10n.helpCenter,
            onPressed: () => Navigator.pushNamed(context, '/help'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.l10n.harborGuide,
            onPressed: () => Navigator.pushNamed(context, '/onboarding'),
          ),
          const SizedBox(height: 24),
          VoyagePanel(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoyageSectionTitle(
                  context.l10n.localDataManagement,
                  icon: Icons.manage_accounts_rounded,
                ),
                const SizedBox(height: 16),
                SecondaryButton(
                  label: context.l10n.resetSettings,
                  icon: Icons.restart_alt_rounded,
                  onPressed: () => _reset(
                    context,
                    context.l10n.resetSettingsTitle,
                    context.l10n.resetSettingsMessage,
                    session.resetSettings,
                  ),
                ),
                const SizedBox(height: 12),
                if (session.isGuest) ...[
                  SecondaryButton(
                    label: context.l10n.resetProfile,
                    icon: Icons.person_outline_rounded,
                    onPressed: () => _reset(
                      context,
                      context.l10n.resetProfileTitle,
                      context.l10n.resetProfileMessage,
                      session.resetProfile,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: context.l10n.clearAll,
                    icon: Icons.delete_outline_rounded,
                    onPressed: () => _reset(
                      context,
                      context.l10n.clearAllTitle,
                      context.l10n.clearAllMessage,
                      onClearAll,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: Text(context.l10n.returnMenu),
          ),
        ],
      ),
    );
  }
}

class _VolumeControl extends StatefulWidget {
  const _VolumeControl({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;
  @override
  State<_VolumeControl> createState() => _VolumeControlState();
}

class _VolumeControlState extends State<_VolumeControl> {
  double? _dragValue;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.l10n.volumeValue(
          widget.label,
          ((_dragValue ?? widget.value) * 100).round(),
        ),
      ),
      Slider(
        label: widget.label,
        semanticFormatterCallback: (v) =>
            context.l10n.percentValue((v * 100).round()),
        value: _dragValue ?? widget.value,
        divisions: 20,
        onChanged: widget.enabled
            ? (v) => setState(() => _dragValue = v)
            : null,
        onChangeEnd: widget.enabled
            ? (v) {
                setState(() => _dragValue = null);
                widget.onChanged(v);
              }
            : null,
      ),
    ],
  );
}
