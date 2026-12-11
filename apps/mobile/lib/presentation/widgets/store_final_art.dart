// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_final_art.dart';
import 'harbor_stage.dart';

class FinalStorePage extends StatelessWidget {
  const FinalStorePage({
    required this.tr,
    required this.balance,
    required this.child,
    super.key,
  });
  final bool tr;
  final int balance;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HarborFinalPalette.navy,
    body: HarborStage(
      child: SafeArea(
        child: ListView(
          key: const ValueKey('art24-store-scroll'),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
          children: [
            Row(
              children: [
                HarborFinalCircle(
                  icon: Icons.arrow_back_rounded,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                ),
                const Expanded(child: HarborPageLogo(height: 56)),
                HarborFinalFrame(
                  radius: 22,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.monetization_on_rounded,
                        size: 20,
                        color: HarborFinalPalette.gold,
                      ),
                      const SizedBox(width: 3),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 54),
                        child: Text(
                          '$balance',
                          style: const TextStyle(
                            color: HarborFinalPalette.cream,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            HarborFinalFrame(
              radius: 25,
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Image.asset(
                      'assets/art/final_store_crate.webp',
                      width: 65,
                      height: 65,
                      cacheWidth: 112,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          tr ? 'Mağaza' : 'Store',
                          key: const ValueKey('art24-title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: HarborFinalPalette.cream,
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        DecoratedBox(
                          decoration: HarborFinalPalette.frame(
                            HarborFinalPalette.yellow,
                            radius: 15,
                            shadow: false,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            child: Text(
                              tr
                                  ? 'Kaynaklar ve yardımcılar'
                                  : 'Resources and helpers',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: HarborFinalPalette.ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            child,
          ],
        ),
      ),
    ),
  );
}

class FinalStoreWallet extends StatelessWidget {
  const FinalStoreWallet({
    required this.tr,
    required this.balance,
    required this.serverBalance,
    required this.trustNote,
    super.key,
  });
  final bool tr;
  final int balance;
  final Object? serverBalance;
  final String trustNote;

  @override
  Widget build(BuildContext context) => HarborFinalFrame(
    radius: 22,
    padding: const EdgeInsets.all(8),
    child: Column(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final personal = _WalletAmount(
              label: tr ? 'Liman parası' : 'Harbor credits',
              amount: '$balance',
              icon: Icons.monetization_on_rounded,
              amountKey: const ValueKey('store-personal-balance'),
            );
            final server = _WalletAmount(
              label: tr ? 'Sunucu kredisi' : 'Server credits',
              amount: '${serverBalance ?? '—'}',
              icon: Icons.shield_rounded,
              amountKey: const ValueKey('store-server-balance'),
            );
            if (box.maxWidth < 240 ||
                MediaQuery.textScalerOf(context).scale(14) > 19) {
              return Column(
                children: [
                  personal,
                  const Divider(color: HarborFinalPalette.gold),
                  server,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: personal),
                Container(width: 1, height: 65, color: HarborFinalPalette.gold),
                Expanded(child: server),
              ],
            );
          },
        ),
        TextButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(tr ? 'Bakiye bilgisi' : 'Balance information'),
              content: Text(trustNote),
              scrollable: true,
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
                ),
              ],
            ),
          ),
          icon: const Icon(Icons.info_outline_rounded, size: 16),
          label: Text(tr ? 'Bakiye bilgisi' : 'Balance information'),
          style: TextButton.styleFrom(
            foregroundColor: HarborFinalPalette.cream,
          ),
        ),
      ],
    ),
  );
}

class _WalletAmount extends StatelessWidget {
  const _WalletAmount({
    required this.label,
    required this.amount,
    required this.icon,
    required this.amountKey,
  });
  final String label, amount;
  final IconData icon;
  final Key amountKey;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: HarborFinalPalette.gold, size: 29),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: HarborFinalPalette.cream,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        amount,
        key: amountKey,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: HarborFinalPalette.cream,
          fontSize: 24,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class FinalStoreSection extends StatelessWidget {
  const FinalStoreSection({
    required this.title,
    required this.icon,
    required this.children,
    super.key,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: HarborFinalFrame(
      colors: HarborFinalPalette.paper,
      radius: 20,
      padding: const EdgeInsets.all(7),
      child: Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            onSurface: HarborFinalPalette.ink,
            primary: HarborFinalPalette.ink,
          ),
          textTheme: Theme.of(context).textTheme.apply(
            bodyColor: HarborFinalPalette.ink,
            displayColor: HarborFinalPalette.ink,
          ),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: HarborFinalPalette.ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HarborFinalFrame(
                radius: 15,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                shadow: false,
                child: Row(
                  children: [
                    Icon(icon, color: HarborFinalPalette.gold, size: 25),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: HarborFinalPalette.cream,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final child in children)
                if (child is ExpansionTile || child is ListTile)
                  Material(type: MaterialType.transparency, child: child)
                else
                  child,
            ],
          ),
        ),
      ),
    ),
  );
}

class FinalStoreProduct extends StatelessWidget {
  const FinalStoreProduct({
    required this.asset,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onPressed,
    this.actionKey,
    super.key,
  });
  final String asset, title, description, actionLabel;
  final VoidCallback? onPressed;
  final Key? actionKey;
  @override
  Widget build(BuildContext context) => HarborFinalFrame(
    colors: HarborFinalPalette.paper,
    radius: 16,
    shadow: false,
    padding: const EdgeInsets.all(7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/art/final_store_$asset.webp',
              width: 70,
              height: 58,
              cacheWidth: 112,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: HarborFinalPalette.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HarborFinalPalette.ink, fontSize: 12),
        ),
        const SizedBox(height: 7),
        HarborFinalButton(
          label: actionLabel,
          actionKey: actionKey,
          colors: HarborFinalPalette.green,
          fontSize: 13,
          height: 43,
          onPressed: onPressed,
        ),
      ],
    ),
  );
}

class FinalStoreProducts extends StatelessWidget {
  const FinalStoreProducts({
    required this.first,
    required this.second,
    super.key,
  });
  final Widget first, second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        box.maxWidth >= 265 && MediaQuery.textScalerOf(context).scale(14) <= 18
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 7),
              Expanded(child: second),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 8), second],
          ),
  );
}
