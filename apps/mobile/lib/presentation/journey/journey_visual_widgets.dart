// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../widgets/harbor_support_page.dart';
import 'journey_geography.dart';

/// Journey-only refinement. ART-09 and other support headers keep their layout.
class JourneyIllustratedHeader extends StatelessWidget {
  const JourneyIllustratedHeader({this.compact = false, super.key});
  final bool compact;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: compact ? 98 : 112,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/art/menu_day_harbor.webp',
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          cacheWidth: 768,
          excludeFromSemantics: true,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x10041D2D),
                Color(0x00041D2D),
                HarborSupportColors.deep,
              ],
              stops: [0, .45, 1],
            ),
          ),
        ),
        const Positioned(
          top: 0,
          left: 56,
          right: 56,
          child: HarborSupportLogo(height: 48),
        ),
        Positioned(
          left: 12,
          top: 40,
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.maybePop(context),
            style: IconButton.styleFrom(
              backgroundColor: HarborSupportColors.deep,
              foregroundColor: HarborSupportColors.gold,
              minimumSize: const Size(48, 48),
              side: const BorderSide(
                color: HarborSupportColors.gold,
                width: 1.5,
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        Positioned(
          bottom: 2,
          left: 70,
          right: 70,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 7,
                decoration: BoxDecoration(
                  color: HarborSupportColors.gold,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCE2A3)),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFFFE5A1),
                    width: 1.5,
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFEFC2), Color(0xFFE8B95F)],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x88001927),
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: const Text(
                  'Journey',
                  style: TextStyle(
                    color: HarborSupportColors.deep,
                    fontSize: 19,
                    fontFamily: 'Roboto',
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class JourneyOrnament extends StatelessWidget {
  const JourneyOrnament({required this.title, super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: Divider(
          color: HarborSupportColors.gold,
          indent: 18,
          endIndent: 8,
        ),
      ),
      const Icon(
        Icons.anchor_rounded,
        color: HarborSupportColors.gold,
        size: 18,
      ),
      Flexible(
        flex: 4,
        fit: FlexFit.tight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            title,
            key: const ValueKey('journey-route-heading'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HarborSupportColors.text,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
      ),
      const Icon(
        Icons.anchor_rounded,
        color: HarborSupportColors.gold,
        size: 18,
      ),
      const Expanded(
        child: Divider(
          color: HarborSupportColors.gold,
          indent: 8,
          endIndent: 18,
        ),
      ),
    ],
  );
}

class JourneyProgressPlaque extends StatelessWidget {
  const JourneyProgressPlaque({
    required this.data,
    required this.tr,
    this.selection = false,
    super.key,
  });
  final JourneyRegionProgress data;
  final bool tr, selection;
  @override
  Widget build(BuildContext context) {
    final percent = data.configured == 0
        ? 0
        : (data.completed / data.configured * 100).round();
    Widget stat(IconData icon, String value, String label) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: HarborSupportColors.gold, size: 20),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: HarborSupportColors.text,
            fontWeight: FontWeight.w900,
            fontSize: 17,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HarborSupportColors.text, fontSize: 10),
        ),
      ],
    );
    final items = selection
        ? [
            stat(
              Icons.anchor_rounded,
              '${data.configured}',
              tr ? 'Mevcut bölüm' : 'Existing levels',
            ),
            stat(
              Icons.star_rounded,
              '${data.stars} / ${data.maximumStars}',
              tr ? 'Toplam yıldız' : 'Total stars',
            ),
            stat(
              Icons.flag_rounded,
              '$percent%',
              tr ? 'Tamamlanma' : 'Completion',
            ),
          ]
        : [
            stat(
              Icons.star_rounded,
              '${data.stars} / ${data.maximumStars}',
              tr ? 'Yıldız' : 'Stars',
            ),
            stat(
              Icons.flag_rounded,
              '${data.completed} / ${data.configured}',
              tr ? 'Tamamlanan bölüm' : 'Completed levels',
            ),
          ];
    final scaled = MediaQuery.textScalerOf(context).scale(12) > 18;
    return Container(
      key: const ValueKey('journey-regional-progress'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: HarborSupportColors.gold, width: 1.5),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF104354), Color(0xFF032331)],
        ),
      ),
      child: Column(
        children: [
          if (scaled)
            Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 16,
              runSpacing: 8,
              children: items,
            )
          else
            IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      const VerticalDivider(
                        color: Color(0x8879A3AD),
                        width: 16,
                        indent: 6,
                        endIndent: 6,
                      ),
                    Expanded(child: items[i]),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '${data.unlocked} ${tr ? 'açık' : 'unlocked'} · ${data.planned} ${tr ? 'planlanan konum' : 'planned locations'}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HarborSupportColors.muted,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class JourneyGoldAction extends StatelessWidget {
  const JourneyGoldAction({
    required this.label,
    required this.onPressed,
    this.icon = Icons.play_arrow_rounded,
    this.buttonKey,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final Key? buttonKey;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: onPressed == null
            ? const [Color(0xFF526A75), Color(0xFF344D5B)]
            : const [Color(0xFFFFF0BC), Color(0xFFFFD16C), Color(0xFFE9AA43)],
      ),
      border: Border.all(
        color: onPressed == null
            ? const Color(0xFF8296A2)
            : const Color(0xFFFFE8AF),
        width: 1.5,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x6600101B),
          offset: Offset(0, 3),
          blurRadius: 4,
        ),
      ],
    ),
    child: FilledButton.icon(
      key: buttonKey,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: HarborSupportColors.deep,
        disabledForegroundColor: HarborSupportColors.muted,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shadowColor: Colors.transparent,
      ),
      icon: Icon(icon, size: 24),
      label: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 19,
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  );
}

/// Static optical connection between the locator and the enlarged region.
class JourneyZoomConnection extends StatelessWidget {
  const JourneyZoomConnection({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 18,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _ZoomFan())),
        Icon(
          Icons.keyboard_double_arrow_down_rounded,
          color: HarborSupportColors.gold,
          size: 24,
        ),
      ],
    ),
  );
}

class _ZoomFan extends CustomPainter {
  const _ZoomFan();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .45, 0)
      ..lineTo(size.width * .55, 0)
      ..lineTo(size.width * .85, size.height)
      ..lineTo(size.width * .15, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x44E7BD70), Color(0x00E7BD70)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_ZoomFan old) => false;
}
