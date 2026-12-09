// Presentation-only sprites for the dense harbor. No game rules live here.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'premium_harbor_art.dart';
import 'quayside_ship_art.dart';

const harborInk = Color(0xFF08345D);
const harborCream = Color(0xFFFFF4D9);
const harborGold = Color(0xFFFFD541);
const harborDialogShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(24)),
  side: BorderSide(color: Color(0xFFE5B74D), width: 2),
);

String cargoArtName(CargoContainer cargo) {
  final color = switch (cargo.properties.colorId?.value) {
    'red' => 'coral',
    'blue' => 'blue',
    'gold' => 'gold',
    'teal' => 'teal',
    _ => 'cream',
  };
  return 'cargo_${color}_${cargo.capacityUnits > 1 ? 'long' : 'small'}';
}

/// Independent directional art; never rotate a baked shadow or game state.
String pro04CargoArtName(CargoContainer cargo, {bool vertical = false}) =>
    'pro04_ref_${cargoArtName(cargo)}_${vertical ? 'y' : 'x'}';

String harborAssetPath(String name) =>
    (name.startsWith('pro04_') ||
        name.startsWith('pro04c_') ||
        name.startsWith('pro04d_'))
    ? 'assets/art/$name.webp'
    : 'assets/art/game_$name.webp';

/// Decoration only. All actions and accessibility belong to the host widget.
class HarborArt extends StatelessWidget {
  const HarborArt(
    this.name, {
    this.fit = BoxFit.contain,
    this.fallback,
    this.tint,
    super.key,
  });
  final String name;
  final BoxFit fit;
  final Widget? fallback;
  final Color? tint;

  @override
  Widget build(BuildContext context) => Image.asset(
    harborAssetPath(name),
    fit: fit,
    color: tint,
    colorBlendMode: tint == null ? null : BlendMode.srcATop,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => fallback ?? const SizedBox.expand(),
  );
}

class HarborWater extends StatelessWidget {
  const HarborWater({super.key});
  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFF087B9B),
              image: DecorationImage(
                image: AssetImage('assets/art/pro04d_sea.webp'),
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
                scale: 1.6,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 154,
            child: Image(
              image: AssetImage('assets/art/pro04d_coast.webp'),
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            top: 108,
            left: 0,
            right: 0,
            height: 48,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00087B9B), Color(0xCC087B9B)],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Empty hull plus the exact cargo in the player snapshot. Deck positions are
/// merely visual; they are not slots, capacity checks or player input targets.
class HarborShipArt extends StatelessWidget {
  const HarborShipArt({
    required this.cargo,
    this.acceptanceColor,
    this.capacity,
    this.topDown = false,
    super.key,
  });
  final List<CargoContainer> cargo;
  final EntityId? acceptanceColor;
  final int? capacity;
  final bool topDown;

  @override
  Widget build(BuildContext context) {
    final actualCapacity = capacity;
    if (actualCapacity != null)
      return PremiumCargoShipArt(
        cargo: cargo,
        capacity: actualCapacity,
        acceptanceColor: acceptanceColor,
        topDown: topDown,
      );
    return QuaysideShipArt(cargo: cargo, color: acceptanceColor);
  }
}
