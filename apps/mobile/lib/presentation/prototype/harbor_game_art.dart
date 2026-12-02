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

/// Decoration only. All actions and accessibility belong to the host widget.
class HarborArt extends StatelessWidget {
  const HarborArt(
    this.name, {
    this.fit = BoxFit.contain,
    this.fallback,
    super.key,
  });
  final String name;
  final BoxFit fit;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/art/game_$name.webp',
    fit: fit,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => fallback ?? const SizedBox.expand(),
  );
}

class HarborWater extends StatelessWidget {
  const HarborWater({super.key});
  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: ColoredBox(
      color: Color(0xFF0785B5),
      child: HarborArt('water', fit: BoxFit.cover),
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
    final itemWidth = 63.0 / columns;
    return IgnorePointer(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 132,
          height: 112,
          child: Stack(
            children: [
              Positioned.fill(
                child: HarborArt(
                  'boat_$boat',
                  fallback: const Icon(
                    Icons.directions_boat_filled,
                    color: harborCream,
                    size: 52,
                  ),
                ),
              ),
              for (var i = 0; i < cargo.length; i++)
                Positioned(
                  left: 13.0 + (i % columns) * itemWidth + (i ~/ columns) * 4.0,
                  top: 59.0 - (i % columns) * 5.0 + (i ~/ columns) * 11.0,
                  width: itemWidth + 2,
                  height: 22,
                  child: HarborArt(
                    cargoArtName(cargo[i]),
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
