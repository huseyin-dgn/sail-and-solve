// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../widgets/components.dart';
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
          confirm: 'Sıfırla',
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
    return AppScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScreenHeading(
            'Ayarlar',
            subtitle: 'Limanını kendine göre ayarla.',
          ),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ses tercihleri',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ses ve titreşim motoru henüz bağlı değil. Bu seçenekler yalnızca tercihlerini kaydeder.',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Müzik'),
                  value: prefs.music,
                  onChanged: (v) => change((p) => p.copyWith(music: v)),
                ),
                _VolumeControl(
                  label: 'Müzik ses seviyesi',
                  value: prefs.musicVolume,
                  enabled: prefs.music,
                  onChanged: (v) => change((p) => p.copyWith(musicVolume: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ses efektleri'),
                  value: prefs.effects,
                  onChanged: (v) => change((p) => p.copyWith(effects: v)),
                ),
                _VolumeControl(
                  label: 'Ses efektleri seviyesi',
                  value: prefs.effectsVolume,
                  enabled: prefs.effects,
                  onChanged: (v) => change((p) => p.copyWith(effectsVolume: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Kontroller',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Titreşim'),
                  value: prefs.vibration,
                  onChanged: (v) => change((p) => p.copyWith(vibration: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Animasyonları azalt'),
                  value: prefs.reduceAnimations,
                  onChanged: (v) =>
                      change((p) => p.copyWith(reduceAnimations: v)),
                ),
                const Text(
                  'Cihazın azaltılmış animasyon tercihi her zaman korunur.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Dil tercihi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<AppLanguage>(
                  initialValue: prefs.language,
                  isExpanded: true,
                  key: ValueKey(prefs.language),
                  decoration: const InputDecoration(
                    labelText: 'Tercih edilen dil',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: AppLanguage.turkish,
                      child: Text('Türkçe'),
                    ),
                    DropdownMenuItem(
                      value: AppLanguage.english,
                      child: Text('English'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) change((p) => p.copyWith(language: v));
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'Dil tercihi kaydedilir. Tam çeviri desteği sonraki aşamada eklenecek; arayüz şimdilik Türkçedir.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: 'Hesap yönetimi',
            onPressed: () => Navigator.pushNamed(context, '/account'),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Uygulama hakkında',
            onPressed: () => showInfo(
              context,
              title: 'Sail & Solve',
              message: 'Sürüm 0.1.0 · Phase 1B\nDeniz temalı liman bulmaca oyunu. Oynanış henüz geliştirilmedi. Profil ve tercihler yalnızca bu cihazda saklanır.',
            ),
          ),
          const SizedBox(height: 24),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Yerel veri yönetimi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                SecondaryButton(
                  label: 'Ayarları sıfırla',
                  onPressed: () => _reset(
                    context,
                    'Ayarlar sıfırlansın mı?',
                    'Ses, kontrol ve dil tercihleri varsayılan değerlere dönecek. Profilin ve oturumun korunacak.',
                    session.resetSettings,
                  ),
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Yerel profili sıfırla',
                  onPressed: () => _reset(
                    context,
                    'Profil sıfırlansın mı?',
                    'Oyuncu adı, avatar ve yerel oyuncu kimliği sıfırlanacak. Yeni bir yerel profil oluşturulacak. Ayarlar, tanıtım durumu ve misafir oturumu korunacak.',
                    session.resetProfile,
                  ),
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Tüm yerel verileri temizle',
                  onPressed: () => _reset(
                    context,
                    'Tüm veriler temizlensin mi?',
                    'Bu uygulamadaki profil, tercihler, misafir oturumu ve tanıtım durumu silinecek. Karşılama ekranına döneceksin. Bu işlem geri alınamaz.',
                    onClearAll,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: const Text('Ana menüye dön'),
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
      Text('${widget.label}: ${((_dragValue ?? widget.value) * 100).round()}%'),
      Slider(
        label: widget.label,
        semanticFormatterCallback: (v) => '${(v * 100).round()} yüzde',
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
