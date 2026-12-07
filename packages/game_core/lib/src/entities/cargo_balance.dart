import 'cargo_container.dart';
import 'entity_id.dart';

enum CargoRegion { frontLeft, frontRight, rearLeft, rearRight }

/// Explicit opt-in: cancelled positions remain consumed; no implicit policy.
enum CargoBalanceReservationOrder { issueSequence }

/// Explicit removal policy: retain survivors and consume empty positions.
enum CargoBalanceVacancyPolicy { continueSequence }

final class CargoBalanceReservation {
  const CargoBalanceReservation(this.sequence, this.region);
  final int sequence;
  final CargoRegion region;
}

mixin CargoBalanceEvaluation {
  CargoBalanceConfiguration get configuration;
  Map<CargoRegion, num> get regionWeights;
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
}

/// Read-only forecast; never substitutes for a ship's real departure balance.
final class CargoBalanceProjection with CargoBalanceEvaluation {
  CargoBalanceProjection({
    required this.configuration,
    required Map<CargoRegion, num> regionWeights,
    required Map<EntityId, CargoBalanceReservation> reservations,
  }) : regionWeights = Map.unmodifiable(regionWeights),
       reservations = Map.unmodifiable(reservations);
  @override
  final CargoBalanceConfiguration configuration;
  @override
  final Map<CargoRegion, num> regionWeights;
  final Map<EntityId, CargoBalanceReservation> reservations;
}

/// Authored cycle: one region per container, independent of size. No defaults.
final class CargoBalanceConfiguration {
  CargoBalanceConfiguration({
    required Iterable<CargoRegion> loadingOrder,
    required this.frontRearTolerance,
    required this.leftRightTolerance,
    this.vacancyPolicy,
    this.manualPlacement = false,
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
  final CargoBalanceVacancyPolicy? vacancyPolicy;
  final bool manualPlacement;
  final List<CargoRegion> loadingOrder;
  final num frontRearTolerance, leftRightTolerance;
}

/// Immutable identity assignments; weights always come from the live manifest.
final class CargoBalanceState with CargoBalanceEvaluation {
  CargoBalanceState._(
    this.configuration,
    Map<EntityId, CargoRegion> assignments,
    this.nextSequence,
    Iterable<CargoContainer> cargo,
    Map<EntityId, int> loadingSequences,
  ) : assignments = Map.unmodifiable(assignments),
      loadingSequences = Map.unmodifiable(loadingSequences) {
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
    const {},
  ).withCargo(cargo);

  /// Persistence-only reconstruction, validated through the normal allocator.
  factory CargoBalanceState.restore(
    CargoBalanceConfiguration configuration,
    Iterable<CargoContainer> cargo,
    Map<EntityId, int> positions,
    int nextSequence, {
    Map<EntityId, CargoRegion>? regions,
  }) {
    final items = cargo.toList();
    if (configuration.manualPlacement &&
        (regions == null ||
            regions.length != items.length ||
            !items.every((c) => regions.containsKey(c.id)))) {
      throw ArgumentError('Missing saved manual balance regions');
    }
    if (nextSequence < 0 ||
        positions.length != items.length ||
        !items.every((c) => positions.containsKey(c.id)) ||
        positions.values.any((p) => p < 0 || p >= nextSequence) ||
        positions.values.toSet().length != positions.length) {
      throw ArgumentError('Invalid saved balance positions');
    }
    return CargoBalanceState._(
      configuration,
      const {},
      nextSequence,
      const [],
      const {},
    ).withCargo(
      items,
      reservations: {
        for (final e in positions.entries)
          e.key: CargoBalanceReservation(
            e.value,
            configuration.manualPlacement
                ? regions![e.key]!
                : configuration.loadingOrder[e.value %
                      configuration.loadingOrder.length],
          ),
      },
    );
  }

  final CargoBalanceConfiguration configuration;
  final Map<EntityId, CargoRegion> assignments;
  final Map<EntityId, int> loadingSequences;
  final int nextSequence;
  late final Map<CargoRegion, num> regionWeights;

  /// Retains surviving assignments and never fills gaps or rearranges cargo.
  CargoBalanceState withCargo(
    Iterable<CargoContainer> cargo, {
    Map<EntityId, CargoBalanceReservation> reservations = const {},
  }) {
    final items = List<CargoContainer>.of(cargo);
    final next = <EntityId, CargoRegion>{};
    final sequences = <EntityId, int>{};
    var sequence = nextSequence;
    for (final item in items) {
      if (next.containsKey(item.id)) throw ArgumentError('Duplicate cargo ID.');
      final reservation = reservations[item.id];
      final position =
          loadingSequences[item.id] ?? reservation?.sequence ?? sequence;
      final previous = assignments[item.id];
      if (position < 0 ||
          position + 1 <= position ||
          sequences.containsValue(position) ||
          (configuration.manualPlacement &&
              previous == null &&
              reservation == null) ||
          (reservation != null &&
              ((!configuration.manualPlacement &&
                      reservation.region !=
                          configuration.loadingOrder[position %
                              configuration.loadingOrder.length]) ||
                  loadingSequences.containsKey(item.id)))) {
        throw ArgumentError('Invalid Cargo Balance reservation.');
      }
      next[item.id] = configuration.manualPlacement
          ? (previous ?? reservation!.region)
          : configuration.loadingOrder[position %
                configuration.loadingOrder.length];
      sequences[item.id] = position;
      if (position >= sequence) sequence = position + 1;
    }
    if (!next.keys.toSet().containsAll(reservations.keys))
      throw ArgumentError('Orphan Cargo Balance reservation.');
    return CargoBalanceState._(configuration, next, sequence, items, sequences);
  }
}
