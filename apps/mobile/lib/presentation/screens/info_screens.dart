// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_info.dart';
import '../localization.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/tutorial_help_section.dart';
import 'introduction_screen.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final questions = [
      (s.guestQuestion, s.guestAnswer, Icons.person_outline_rounded),
      (s.offlineQuestion, s.offlineAnswer, Icons.wifi_off_rounded),
      (s.storageQuestion, s.storageAnswer, Icons.shield_outlined),
      (s.settingsQuestion, s.settingsAnswer, Icons.settings_rounded),
      (s.resetQuestion, s.resetAnswer, Icons.restart_alt_rounded),
      (s.accountQuestion, s.accountAnswer, Icons.manage_accounts_rounded),
      (s.playQuestion, s.playAnswer, Icons.sports_esports_rounded),
    ];
    return HarborSupportPage(
      title: s.helpCenter,
      subtitle: s.helpSubtitle,
      icon: Icons.support_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: const ValueKey('help-game-introduction'),
            leading: const Icon(Icons.sailing_rounded),
            title: Text(s.gameIntroduction),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/introduction'),
                builder: (_) => const IntroductionScreen(replay: true),
              ),
            ),
          ),
          const TutorialHelpSection(),
          HarborSupportHeading(s.faq, icon: Icons.help_outline_rounded),
          const SizedBox(height: 12),
          for (var i = 0; i < questions.length; i++) ...[
            HarborSupportSection(
              key: PageStorageKey('support-faq-$i'),
              title: questions[i].$1,
              icon: questions[i].$3,
              children: [Text(questions[i].$2)],
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          HarborSupportPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HarborSupportHeading(s.aboutGame, icon: Icons.info_outline),
                const SizedBox(height: 12),
                Text(s.gameDescription),
                const SizedBox(height: 8),
                Text(s.developmentNotice),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => HarborSupportPage(
    title: context.l10n.about,
    icon: Icons.anchor_rounded,
    child: HarborSupportPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const HarborSupportLogo(height: 116),
          const SizedBox(height: 12),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: HarborSupportColors.sea,
                border: Border.all(color: HarborSupportColors.gold),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Text(
                  context.l10n.versionLabel(AppInfo.version),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HarborSupportColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(context.l10n.gameDescription, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(context.l10n.developmentNotice, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          HarborSupportAction(
            label: context.l10n.licenses,
            icon: Icons.description_outlined,
            onPressed: () => showLicensePage(
              context: context,
              applicationName: AppInfo.name,
              applicationVersion: AppInfo.version,
            ),
          ),
        ],
      ),
    ),
  );
}
