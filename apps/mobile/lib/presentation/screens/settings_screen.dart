// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/local_actions.dart';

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
    final isTurkish = Localizations.localeOf(context).languageCode == 'tr';
    void change(AppPreferences Function(AppPreferences) update) =>
        runLocalAction(context, () => session.updatePreferences(update));
    return HarborSupportPage(
      title: context.l10n.settings,
      subtitle: context.l10n.settingsSubtitle,
      icon: Icons.settings_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session.profile != null) ...[
            HarborSupportAction(
              label: session.profile!.name,
              subtitle: context.l10n.profileTitle,
              leading: ClipOval(
                child: ProfileAvatar(
                  avatar: session.profile!.avatar,
                  radius: 24,
                ),
              ),
              onPressed: () => Navigator.pushNamed(context, '/profile'),
            ),
            const SizedBox(height: 12),
          ],
          HarborSupportSection(
            key: const PageStorageKey('support-sound'),
            title: context.l10n.soundPreferences,
            icon: Icons.volume_up_rounded,
            subtitle: isTurkish
                ? 'Müzik ve ses efektlerini ayarla.'
                : 'Adjust music and sound effects.',
            children: [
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
          const SizedBox(height: 12),
          HarborSupportSection(
            key: const PageStorageKey('support-controls'),
            title: context.l10n.controls,
            icon: Icons.sports_esports_rounded,
            subtitle: isTurkish
                ? 'Titreşim ve hareket tercihlerini ayarla.'
                : 'Adjust vibration and motion preferences.',
            children: [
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
          const SizedBox(height: 12),
          HarborSupportSection(
            key: const PageStorageKey('support-language'),
            title: context.l10n.languagePreference,
            icon: Icons.language_rounded,
            subtitle: isTurkish
                ? 'Oyun dilini seç.'
                : 'Choose the game language.',
            children: [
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
          const SizedBox(height: 12),
          if (session.isGuest) ...[
            HarborSupportAction(
              label: context.l10n.accountManagement,
              icon: Icons.manage_accounts_rounded,
              onPressed: () => Navigator.pushNamed(context, '/account'),
            ),
            const SizedBox(height: 12),
          ],
          HarborSupportAction(
            label: isTurkish ? 'Bildirimler' : 'Notifications',
            icon: Icons.notifications_outlined,
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
          const SizedBox(height: 12),
          HarborSupportAction(
            label: isTurkish ? 'Hizmet durumu' : 'Service status',
            icon: Icons.info_outline_rounded,
            onPressed: () => Navigator.pushNamed(context, '/service-status'),
          ),
          const SizedBox(height: 12),
          HarborSupportAction(
            label: context.l10n.about,
            icon: Icons.info_outline_rounded,
            onPressed: () => Navigator.pushNamed(context, '/about'),
          ),
          const SizedBox(height: 12),
          HarborSupportAction(
            label: context.l10n.helpCenter,
            icon: Icons.menu_book_rounded,
            onPressed: () => Navigator.pushNamed(context, '/help'),
          ),
          const SizedBox(height: 24),
          HarborSupportPanel(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HarborSupportHeading(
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
