import 'cargo_container.dart';
import 'entity_id.dart';

enum CargoRegion { frontLeft, frontRight, rearLeft, rearRight }

/// Authored cycle: one region per container, independent of size. No defaults.
final class CargoBalanceConfiguration {
  CargoBalanceConfiguration({
    required Iterable<CargoRegion> loadingOrder,
    required this.frontRearTolerance,
    required this.leftRightTolerance,
  }) : loadingOrder = List.unmodifiable(loadingOrder) {
    if (this.loadingOrder.length != CargoRegion.values.length ||
        this.loadingOrder.toSet().length != CargoRegion.values.length ||
        !frontRearTolerance.isFinite ||
        frontRearTolerance < 0 ||
        !leftRightTolerance.isFinite ||
        leftRightTolerance < 0) {
      throw ArgumentError('Invalid Cargo Balance configuration.');
    }
  }
  final List<CargoRegion> loadingOrder;
  final num frontRearTolerance, leftRightTolerance;
}

/// Immutable identity assignments; weights always come from the live manifest.
final class CargoBalanceState {
  CargoBalanceState._(
    this.configuration,
    Map<EntityId, CargoRegion> assignments,
    this.nextSequence,
    Iterable<CargoContainer> cargo,
  ) : assignments = Map.unmodifiable(assignments) {
    final weights = <CargoRegion, num>{
      for (final region in CargoRegion.values) region: 0,
    };
    for (final item in cargo) {
      final region = assignments[item.id]!;
      weights[region] = weights[region]! + item.weight;
    }
    regionWeights = Map.unmodifiable(weights);
  }
  factory CargoBalanceState.initial(
    CargoBalanceConfiguration configuration,
    Iterable<CargoContainer> cargo,
  ) => CargoBalanceState._(
    configuration,
    const {},
    0,
    const [],
  ).withCargo(cargo);

  final CargoBalanceConfiguration configuration;
  final Map<EntityId, CargoRegion> assignments;
  final int nextSequence;
  late final Map<CargoRegion, num> regionWeights;
  num get front =>
      regionWeights[CargoRegion.frontLeft]! +
      regionWeights[CargoRegion.frontRight]!;
  num get rear =>
      regionWeights[CargoRegion.rearLeft]! +
      regionWeights[CargoRegion.rearRight]!;
  num get left =>
      regionWeights[CargoRegion.frontLeft]! +
      regionWeights[CargoRegion.rearLeft]!;
  num get right =>
      regionWeights[CargoRegion.frontRight]! +
      regionWeights[CargoRegion.rearRight]!;
  num get frontRearDifference => (front - rear).abs();
  num get leftRightDifference => (left - right).abs();
  bool get isBalanced =>
      frontRearDifference <= configuration.frontRearTolerance &&
      leftRightDifference <= configuration.leftRightTolerance;

  /// Retains surviving assignments and never fills gaps or rearranges cargo.
  CargoBalanceState withCargo(Iterable<CargoContainer> cargo) {
    final items = List<CargoContainer>.of(cargo);
    final next = <EntityId, CargoRegion>{};
    var sequence = nextSequence;
    for (final item in items) {
      if (next.containsKey(item.id)) throw ArgumentError('Duplicate cargo ID.');
      next[item.id] =
          assignments[item.id] ??
          configuration.loadingOrder[sequence++ %
              configuration.loadingOrder.length];
    }
    return CargoBalanceState._(configuration, next, sequence, items);
  }
}
