// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_info.dart';
import '../localization.dart';
import '../widgets/components.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final questions = [
      (s.guestQuestion, s.guestAnswer),
      (s.offlineQuestion, s.offlineAnswer),
      (s.storageQuestion, s.storageAnswer),
      (s.settingsQuestion, s.settingsAnswer),
      (s.resetQuestion, s.resetAnswer),
      (s.accountQuestion, s.accountAnswer),
      (s.playQuestion, s.playAnswer),
    ];
    return AppScreen(
      calm: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading(s.helpCenter, subtitle: s.helpSubtitle),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.aboutGame,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(s.gameDescription),
                const SizedBox(height: 8),
                Text(s.developmentNotice),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SecondaryButton(
            label: s.harborGuide,
            onPressed: () => Navigator.pushNamed(context, '/onboarding'),
          ),
          const SizedBox(height: 24),
          Text(s.faq, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          GameCard(
            child: Column(
              children: questions
                  .map(
                    (question) => ExpansionTile(
                      key: ValueKey(question.$1),
                      tilePadding: EdgeInsets.zero,
                      title: Text(question.$1),
                      childrenPadding: const EdgeInsets.only(bottom: 16),
                      children: [Text(question.$2)],
                    ),
                  )
                  .toList(),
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
  Widget build(BuildContext context) => AppScreen(
    calm: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeading(context.l10n.about),
        GameCard(
          child: Column(
            children: [
              const GameBrand(compact: true),
              Text(context.l10n.versionLabel(AppInfo.version)),
              const SizedBox(height: 20),
              Text(context.l10n.gameDescription, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(context.l10n.developmentNotice, textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SecondaryButton(
          label: context.l10n.licenses,
          onPressed: () => showLicensePage(
            context: context,
            applicationName: AppInfo.name,
            applicationVersion: AppInfo.version,
          ),
        ),
      ],
    ),
  );
}
