// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/form_rules.dart';
import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/avatar_visuals.dart';
import '../widgets/components.dart';
import '../widgets/harbor_final_art.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/local_actions.dart';
import '../widgets/player_progression_widgets.dart';
import '../widgets/profile_final_art.dart';
import 'daily_missions_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  bool _editingName = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _name.text =
          AppScope.of(context).profile?.name ?? context.l10n.avatarCaptain;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final session = AppScope.of(context);
    await runLocalAction(context, () => session.updateName(_name.text));
    if (mounted) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final l = context.l10n;
    final profile = session.profile;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    int? balance;
    try {
      balance = session.playerProgression.wallet.balance;
    } catch (_) {
      // Unavailable progression is not a zero balance.
    }
    return FinalProfilePage(
      balance: balance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HarborFinalFrame(
            radius: 26,
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: TextButton(
                    key: const ValueKey('profile-avatar-picker'),
                    style: TextButton.styleFrom(
                      foregroundColor: HarborSupportColors.gold,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    onPressed: () => Navigator.pushNamed(context, '/avatars'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CaptainMedallion(
                          avatar: profile?.avatar ?? PlayerAvatar.captain,
                          diameter: 108,
                          editable: true,
                        ),
                        Text(
                          l.chooseAvatar,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(
                  profile?.name ?? l.avatarCaptain,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HarborFinalPalette.cream,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(color: Color(0x99001628), offset: Offset(0, 2)),
                    ],
                  ),
                ),
                if (session.isGuest) ...[
                  const SizedBox(height: 5),
                  Center(
                    child: HarborFinalFrame(
                      colors: HarborFinalPalette.yellow,
                      radius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 18,
                            color: HarborFinalPalette.ink,
                          ),
                          Text(
                            l.guestAccount,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: HarborFinalPalette.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const PlayerProgressionPanel(
                  harborStyle: true,
                  showDetails: false,
                ),
                TextButton.icon(
                  key: const ValueKey('profile-edit-name'),
                  onPressed: _saving
                      ? null
                      : () => setState(() => _editingName = !_editingName),
                  style: TextButton.styleFrom(
                    foregroundColor: HarborFinalPalette.gold,
                    minimumSize: const Size(48, 44),
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: Text(
                    _editingName
                        ? (tr ? 'Düzenlemeyi kapat' : 'Close editor')
                        : (tr ? 'Adı düzenle' : 'Edit name'),
                  ),
                ),
                if (_editingName)
                  Form(
                    key: _form,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: LayoutBuilder(
                      builder: (context, bounds) {
                        final field = TextFormField(
                          controller: _name,
                          autocorrect: false,
                          validator: (value) =>
                              l.formError(FormRules.name(value)),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: l.username,
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                            ),
                            errorMaxLines: 3,
                          ),
                        );
                        final save = FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: HarborSupportColors.gold,
                            foregroundColor: HarborSupportColors.deep,
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                          onPressed: _saving ? null : _save,
                          child: Text(l.saveName, textAlign: TextAlign.center),
                        );
                        if (bounds.maxWidth < 285 ||
                            MediaQuery.textScalerOf(context).scale(14) > 17) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [field, const SizedBox(height: 6), save],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: field),
                            const SizedBox(width: 6),
                            save,
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FinalProfileAction(
            label: tr ? 'Mağaza' : 'Store',
            asset: 'store',
            subtitle: tr ? 'Kaynaklar ve yardımcılar' : 'Resources and helpers',
            icon: Icons.storefront_rounded,
            onPressed: () => Navigator.pushNamed(context, '/store'),
          ),
          const SizedBox(height: 8),
          FinalProfileAction(
            label: l.rankedTitle,
            asset: 'ranked',
            subtitle: tr
                ? 'Sıralama ve sefer durumu'
                : 'Rankings and voyage status',
            icon: Icons.emoji_events_rounded,
            onPressed: () => Navigator.pushNamed(context, '/ranked'),
          ),
          const SizedBox(height: 8),
          FinalProfileAction(
            key: const ValueKey('profile-achievements'),
            label: l.progressAchievements,
            asset: 'achievements',
            subtitle: tr ? 'Ödüller ve rozetler' : 'Rewards and badges',
            icon: Icons.emoji_events_rounded,
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const DailyMissionsScreen(
                  initialTab: PlayerRewardsTab.achievements,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FinalProfileAction(
            label: l.dailyMissions,
            asset: 'missions',
            subtitle: tr ? 'Bugünkü hedefler' : 'Today’s goals',
            icon: Icons.event_available_rounded,
            onPressed: () => Navigator.pushNamed(context, '/daily'),
          ),
          const SizedBox(height: 8),
          FinalProfileAction(
            key: const ValueKey('profile-more'),
            label: tr ? 'Diğer özellikler' : 'More features',
            asset: 'more',
            subtitle: tr
                ? 'İstatistikler ve daha fazlası'
                : 'Statistics and more',
            icon: Icons.apps_rounded,
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const _ProfileDetailsScreen(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          HarborFinalButton(
            label: l.accountManagement,
            icon: Icons.manage_accounts_rounded,
            colors: HarborFinalPalette.yellow,
            foreground: HarborFinalPalette.ink,
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/account'),
          ),
          TextButton(
            onPressed: () => returnToMenu(context),
            child: Text(l.returnMenu),
          ),
          const _CaptainWaveFooter(),
        ],
      ),
    );
  }
}

class _ProfileDetailsScreen extends StatelessWidget {
  const _ProfileDetailsScreen();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    return HarborSupportPage(
      title: tr ? 'Diğer özellikler' : 'More features',
      icon: Icons.apps_rounded,
      compactHeader: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PlayerProgressionPanel(harborStyle: true, showSummary: false),
          const SizedBox(height: 8),
          HarborSupportAction(
            key: const ValueKey('profile-statistics'),
            label: tr ? 'Seyir defteri' : 'Captain’s log',
            subtitle: tr
                ? 'İstatistikler, rekorlar ve sefer geçmişi.'
                : 'Statistics, records and run history.',
            icon: Icons.insights_rounded,
            onPressed: () => Navigator.pushNamed(context, '/statistics'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.onlineAccount,
            icon: Icons.manage_accounts_rounded,
            onPressed: () => Navigator.pushNamed(context, '/online'),
          ),
          const SizedBox(height: 8),
          HarborSupportAction(
            label: l.betaContent,
            icon: Icons.apps_rounded,
            onPressed: () => Navigator.pushNamed(context, '/beta'),
          ),
        ],
      ),
    );
  }
}

class AvatarSelectionScreen extends StatefulWidget {
  const AvatarSelectionScreen({super.key});

  @override
  State<AvatarSelectionScreen> createState() => _AvatarSelectionScreenState();
}

class _AvatarSelectionScreenState extends State<AvatarSelectionScreen> {
  PlayerAvatar? _selection;
  bool _saving = false;

  Future<void> _confirm(PlayerAvatar avatar) async {
    if (_saving) return;
    setState(() => _saving = true);
    final session = AppScope.of(context);
    final saved = await runLocalAction(
      context,
      () => session.updateAvatar(avatar),
    );
    if (!mounted) return;
    if (saved && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final l = context.l10n;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final selected =
        _selection ?? session.profile?.avatar ?? PlayerAvatar.captain;
    return PopScope(
      canPop: !_saving,
      child: HarborSupportPage(
        title: l.chooseAvatar,
        icon: Icons.anchor_rounded,
        compactHeader: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _CaptainMedallion(avatar: selected, diameter: 116)),
            const SizedBox(height: 4),
            Center(
              child: InfoChip(
                selected.label(context),
                color: HarborSupportColors.gold,
              ),
            ),
            const SizedBox(height: 8),
            Text(l.avatarSubtitle, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, bounds) {
                final scale = MediaQuery.textScalerOf(context).scale(12);
                final columns = bounds.maxWidth >= 320 && scale <= 14
                    ? 4
                    : bounds.maxWidth >= 270 && scale <= 17
                    ? 3
                    : bounds.maxWidth >= 220 && scale <= 28
                    ? 2
                    : 1;
                const spacing = 6.0;
                final width =
                    (bounds.maxWidth - spacing * (columns - 1)) / columns;
                final diameter = (width - 14).clamp(40.0, 76.0).toDouble();
                final height = diameter + scale * 3.6 + 32;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final avatar in PlayerAvatar.values)
                      SizedBox(
                        width: width,
                        height: height,
                        child: _AvatarChoice(
                          avatar: avatar,
                          diameter: diameter,
                          selected: selected == avatar,
                          onPressed: _saving
                              ? null
                              : () => setState(() => _selection = avatar),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _CaptainGoldButton(
              key: const ValueKey('avatar-confirm'),
              label: tr ? 'Avatarı seç' : 'Use avatar',
              icon: Icons.check_rounded,
              onPressed: _saving ? null : () => _confirm(selected),
            ),
            const SizedBox(height: 8),
            const _CaptainWaveFooter(),
          ],
        ),
      ),
    );
  }
}

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.avatar,
    required this.diameter,
    required this.selected,
    required this.onPressed,
  });
  final PlayerAvatar avatar;
  final double diameter;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      key: ValueKey('avatar-choice-${avatar.name}'),
      style: OutlinedButton.styleFrom(
        foregroundColor: HarborSupportColors.text,
        backgroundColor: selected
            ? const Color(0xFF17516A)
            : HarborSupportColors.panel,
        side: BorderSide(
          color: selected ? const Color(0xFFFFD56F) : HarborSupportColors.gold,
          width: selected ? 2.5 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
        minimumSize: const Size(48, 48),
      ),
      onPressed: onPressed,
      child: Column(
        children: [
          _GoldAvatar(avatar: avatar, diameter: diameter),
          const SizedBox(height: 4),
          Expanded(
            child: Center(
              child: Text(
                avatar.label(context),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (selected)
            const Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: HarborSupportColors.gold,
            )
          else
            const SizedBox(height: 20),
        ],
      ),
    ),
  );
}

class _GoldAvatar extends StatelessWidget {
  const _GoldAvatar({required this.avatar, required this.diameter});
  final PlayerAvatar avatar;
  final double diameter;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE8A3), Color(0xFFC58A30), Color(0xFFFFD87A)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: ClipOval(
          child: ProfileAvatar(avatar: avatar, radius: diameter / 2 - 3),
        ),
      ),
    ),
  );
}

class _CaptainMedallion extends StatelessWidget {
  const _CaptainMedallion({
    required this.avatar,
    required this.diameter,
    this.editable = false,
  });
  final PlayerAvatar avatar;
  final double diameter;
  final bool editable;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: diameter + 86,
    height: diameter,
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _CaptainLaurelPainter()),
          ),
        ),
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            _GoldAvatar(avatar: avatar, diameter: diameter),
            if (editable)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: HarborSupportColors.deep,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: HarborSupportColors.gold,
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.edit_rounded,
                  color: HarborSupportColors.gold,
                  size: 17,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _CaptainGoldButton extends StatelessWidget {
  const _CaptainGoldButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: onPressed == null
          ? null
          : const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFEAC0), Color(0xFFE8B351)],
            ),
      border: Border.all(color: HarborSupportColors.gold),
      borderRadius: BorderRadius.circular(22),
    ),
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: HarborSupportColors.deep,
        shadowColor: Colors.transparent,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _CaptainLaurelPainter extends CustomPainter {
  const _CaptainLaurelPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final leaf = Paint()..color = const Color(0xFFE7BD70);
    final stem = Paint()
      ..color = const Color(0xFFBA843A)
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      final x = size.width / 2 - size.height / 2 - 8;
      final h = size.height;
      final path = Path()
        ..moveTo(x + 8, h * .86)
        ..quadraticBezierTo(x - 24, h * .61, x - 10, h * .22);
      canvas.drawPath(path, stem);
      for (var i = 0; i < 5; i++) {
        final cy = h * (.30 + i * .115);
        final cx = x - 15 + (i - 2).abs() * 2.5;
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(cx + side * 4.5, cy);
          canvas.rotate(side * .65);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 5, height: 14),
            leaf,
          );
          canvas.restore();
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CaptainLaurelPainter oldDelegate) => false;
}

class _CaptainWaveFooter extends StatelessWidget {
  const _CaptainWaveFooter();
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 16,
    width: double.infinity,
    child: RepaintBoundary(child: CustomPaint(painter: _CaptainWavePainter())),
  );
}

class _CaptainWavePainter extends CustomPainter {
  const _CaptainWavePainter();
  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in [
      (const Color(0xFF12516D), 3.0),
      (const Color(0xFF1E7591), 8.0),
    ]) {
      final path = Path()..moveTo(0, entry.$2);
      for (var i = 0; i < 4; i++) {
        final x = size.width * i / 4;
        final step = size.width / 4;
        path.quadraticBezierTo(
          x + step / 2,
          entry.$2 + (i.isEven ? 10 : -10),
          x + step,
          entry.$2,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = entry.$1
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CaptainWavePainter oldDelegate) => false;
}
