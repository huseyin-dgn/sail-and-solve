import 'cargo_balance.dart';
import 'cargo_transfer_state.dart';
import 'entity_id.dart';
import 'ship.dart';

/// No production defaults: a level explicitly supplies its economy.
final class FutureMoveConfiguration {
  FutureMoveConfiguration({
    required this.enabled,
    required Map<EntityId, int> delays,
    required this.maxPending,
    required this.cancellationLimit,
    this.cancellationConsumesMove,
    this.balanceReservationOrder,
  }) : delays = Map.unmodifiable(delays) {
    if (maxPending < 0 ||
        cancellationLimit < 0 ||
        (enabled && maxPending == 0) ||
        delays.values.any((delay) => delay <= 0) ||
        (!enabled &&
            (delays.isNotEmpty || maxPending != 0 || cancellationLimit != 0))) {
      throw ArgumentError('Invalid Future Move configuration');
    }
  }
  final bool enabled;
  final Map<EntityId, int> delays;
  final int maxPending;
  final int cancellationLimit;

  /// Unsettled product policy. Null denies cancellation rather than guessing.
  final bool? cancellationConsumesMove;
  final CargoBalanceReservationOrder? balanceReservationOrder;
  int delayFor(EntityId cargoId) => enabled ? delays[cargoId] ?? 0 : 0;
}

enum PendingTransferStatus { pending, completed, cancelled, failed }

final class PendingCargoMember {
  const PendingCargoMember({
    required this.cargoId,
    required this.source,
    required this.shipId,
    required this.pointId,
    required this.reservedCapacity,
    required this.reservedWeight,
    this.areaId,
    this.balanceReservation,
  });
  final CargoBalanceReservation? balanceReservation;
  final EntityId cargoId, shipId, pointId;
  final EntityId? areaId;
  final CargoAddress source;
  final int reservedCapacity;
  final num reservedWeight;
}

/// A reference to cargo still owned by its original source, never another owner.
final class PendingCargoTransfer {
  PendingCargoTransfer({
    required this.id,
    this.areaId,
    this.groupId,
    Iterable<PendingCargoMember> additionalMembers = const [],
    required this.sequence,
    required this.cargoId,
    required this.source,
    required this.shipId,
    required this.pointId,
    required this.issuedTurn,
    required this.completionTurn,
    required this.reservedCapacity,
    required this.reservedWeight,
    this.status = PendingTransferStatus.pending,
    this.balanceReservation,
  }) : additionalMembers = List.unmodifiable(additionalMembers) {
    if ((groupId == null && this.additionalMembers.isNotEmpty) ||
        (groupId != null &&
            (this.additionalMembers.isEmpty ||
                this.additionalMembers.length > 2)) ||
        members.map((m) => m.cargoId).toSet().length != members.length) {
      throw ArgumentError('Invalid pending group membership');
    }
  }
  final EntityId? groupId;
  final List<PendingCargoMember> additionalMembers;
  List<PendingCargoMember> get members => List.unmodifiable([
    PendingCargoMember(
      cargoId: cargoId,
      source: source,
      shipId: shipId,
      pointId: pointId,
      reservedCapacity: reservedCapacity,
      reservedWeight: reservedWeight,
      areaId: areaId,
      balanceReservation: balanceReservation,
    ),
    ...additionalMembers,
  ]);
  final EntityId id, cargoId, shipId, pointId;
  final EntityId? areaId;
  final int sequence, issuedTurn, completionTurn, reservedCapacity;
  final CargoAddress source;
  final num reservedWeight;
  final PendingTransferStatus status;
  final CargoBalanceReservation? balanceReservation;
  PendingCargoTransfer withStatus(PendingTransferStatus value) =>
      PendingCargoTransfer(
        id: id,
        groupId: groupId,
        additionalMembers: additionalMembers,
        areaId: areaId,
        sequence: sequence,
        cargoId: cargoId,
        source: source,
        shipId: shipId,
        pointId: pointId,
        issuedTurn: issuedTurn,
        completionTurn: completionTurn,
        reservedCapacity: reservedCapacity,
        reservedWeight: reservedWeight,
        status: value,
        balanceReservation: balanceReservation,
      );
}

final class ShipReservation {
  const ShipReservation(this.capacity, this.weight);
  final int capacity;
  final num weight;
}

/// Engine-owned immutable ledger. Reservations and locks are derived, so they
/// cannot diverge or duplicate cargo ownership during restoration.
final class FutureMoveState {
  FutureMoveState({
    Iterable<PendingCargoTransfer> operations = const [],
    required this.cancellationsRemaining,
    this.nextSequence = 0,
  }) : operations = List.unmodifiable(operations);
  final List<PendingCargoTransfer> operations;
  final int cancellationsRemaining, nextSequence;
  List<PendingCargoTransfer> get pending => List.unmodifiable(
    operations.where(
      (operation) => operation.status == PendingTransferStatus.pending,
    ),
  );
  bool isLocked(EntityId cargoId) => pending.any(
    (operation) => operation.members.any((member) => member.cargoId == cargoId),
  );

  /// All issued positions remain consumed, including cancellation/failure.
  int nextBalanceSequence(Ship ship) {
    var next = ship.balance?.nextSequence ?? 0;
    for (final member in operations.expand((operation) => operation.members)) {
      final position = member.balanceReservation?.sequence;
      if (member.shipId == ship.id && position != null && position >= next)
        next = position + 1;
    }
    return next;
  }

  CargoBalanceProjection? projectedBalance(Ship ship) {
    final actual = ship.balance;
    if (actual == null) return null;
    final weights = {...actual.regionWeights};
    final assigned = <EntityId, CargoBalanceReservation>{};
    final positions = actual.loadingSequences.values.toSet();
    for (final member in pending.expand((operation) => operation.members)) {
      if (member.shipId != ship.id) continue;
      final reservation = member.balanceReservation;
      if (reservation == null ||
          actual.assignments.containsKey(member.cargoId) ||
          assigned.containsKey(member.cargoId) ||
          reservation.sequence < 0 ||
          !positions.add(reservation.sequence) ||
          (!actual.configuration.manualPlacement &&
              reservation.region !=
                  actual.configuration.loadingOrder[reservation.sequence %
                      actual.configuration.loadingOrder.length]))
        throw ArgumentError('Inconsistent Cargo Balance ledger.');
      assigned[member.cargoId] = reservation;
      weights[reservation.region] =
          weights[reservation.region]! + member.reservedWeight;
    }
    return CargoBalanceProjection(
      configuration: actual.configuration,
      regionWeights: weights,
      reservations: assigned,
    );
  }

  Map<EntityId, ShipReservation> get reservations {
    final result = <EntityId, ShipReservation>{};
    for (final operation in pending) {
      for (final member in operation.members) {
        final previous = result[member.shipId] ?? const ShipReservation(0, 0);
        result[member.shipId] = ShipReservation(
          previous.capacity + member.reservedCapacity,
          previous.weight + member.reservedWeight,
        );
      }
    }
    return Map.unmodifiable(result);
  }
}
