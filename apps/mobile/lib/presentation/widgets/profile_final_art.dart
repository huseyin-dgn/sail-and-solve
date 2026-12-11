// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import 'harbor_final_art.dart';
import 'harbor_stage.dart';
import 'premium_ui.dart';

/// Dedicated captain home. Other support pages keep their existing layout.
class FinalProfilePage extends StatelessWidget {
  const FinalProfilePage({
    required this.balance,
    required this.child,
    super.key,
  });
  final int? balance;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: PremiumTheme.data.copyWith(
      colorScheme: PremiumTheme.data.colorScheme.copyWith(
        surface: HarborFinalPalette.navy,
        onSurface: HarborFinalPalette.cream,
        primary: HarborFinalPalette.gold,
        onPrimary: HarborFinalPalette.ink,
      ),
    ),
    child: Scaffold(
      backgroundColor: HarborFinalPalette.navy,
      body: HarborStage(
        child: SafeArea(
          child: SingleChildScrollView(
            key: const PageStorageKey('harbor-support-scroll'),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    HarborFinalCircle(
                      icon: Icons.arrow_back_rounded,
                      tooltip: context.l10n.back,
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    const Expanded(child: HarborPageLogo(height: 56)),
                    HarborFinalFrame(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.monetization_on_rounded,
                            color: HarborFinalPalette.gold,
                            size: 21,
                          ),
                          const SizedBox(width: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 56),
                            child: Text(
                              balance == null ? '—' : '$balance',
                              key: const ValueKey('profile-header-wallet'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: HarborFinalPalette.cream,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class FinalProfileAction extends StatelessWidget {
  const FinalProfileAction({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.asset,
    required this.onPressed,
    super.key,
  });
  final String label, subtitle, asset;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => HarborFinalFrame(
    colors: HarborFinalPalette.paper,
    radius: 19,
    padding: EdgeInsets.zero,
    child: TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: HarborFinalPalette.ink,
        padding: const EdgeInsets.fromLTRB(8, 5, 7, 5),
        minimumSize: const Size(48, 55),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/art/final_profile_$asset.webp',
              width: 46,
              height: 43,
              fit: BoxFit.contain,
              cacheWidth: 104,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => Container(
                width: 46,
                height: 43,
                color: HarborFinalPalette.navy,
                child: Icon(icon, color: HarborFinalPalette.gold, size: 27),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(width: 1, height: 36, color: const Color(0xFFD0AB66)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: HarborFinalPalette.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF3C5668),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: HarborFinalPalette.ink,
            size: 25,
          ),
        ],
      ),
    ),
  );
}
