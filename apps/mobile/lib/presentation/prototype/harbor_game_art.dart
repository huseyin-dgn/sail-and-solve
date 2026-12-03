// Presentation-only sprites for the dense harbor. No game rules live here.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_arena.dart' show cargoColor;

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
    'pro04c_${cargoArtName(cargo)}_${vertical ? 'y' : 'x'}';

String harborAssetPath(String name) => (name.startsWith('pro04_') || name.startsWith('pro04c_'))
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
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xFF0C6489),
        image: DecorationImage(
          image: AssetImage('assets/art/pro04c_water.webp'),
          repeat: ImageRepeat.repeat,
          fit: BoxFit.none,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}

/// Empty hull plus the exact cargo in the player snapshot. Deck positions are
/// merely visual; they are not slots, capacity checks or player input targets.
class HarborShipArt extends StatelessWidget {
  const HarborShipArt({required this.cargo, this.acceptanceColor, super.key});
  final List<CargoContainer> cargo;
  final EntityId? acceptanceColor;

  @override
  Widget build(BuildContext context) {
    final boat = switch (acceptanceColor?.value) {
      'red' => 'coral',
      'teal' => 'teal',
      'gold' => 'gold',
      _ => 'blue',
    };
    // Six across two rows for the current prototype; more loads shrink to fit.
    final columns = cargo.length > 6 ? (cargo.length + 1) ~/ 2 : 3;
    final itemWidth = 58.0 / columns;
    return IgnorePointer(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 132,
          height: 96,
          child: Stack(
            children: [
              Positioned.fill(
                child: HarborArt(
                  'pro04_ref_boat_$boat',
                  fallback: const Icon(
                    Icons.directions_boat_filled,
                    color: harborCream,
                    size: 52,
                  ),
                ),
              ),
              for (var i = 0; i < cargo.length; i++)
                Positioned(
                  left: 58.0 + (i % columns) * itemWidth,
                  top: 54.0 + (i ~/ columns) * 9.0,
                  width: itemWidth,
                  height: 14,
                  child: HarborArt(
                    pro04CargoArtName(cargo[i]),
                    fit: BoxFit.fill,
                    fallback: DecoratedBox(
                      decoration: BoxDecoration(
                        color: cargoColor(cargo[i].properties.colorId),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
