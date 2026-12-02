import 'cargo_transfer_state.dart';
import 'entity_id.dart';

/// No production defaults: a level explicitly supplies its economy.
final class FutureMoveConfiguration {
  FutureMoveConfiguration({
    required this.enabled,
    required Map<EntityId, int> delays,
    required this.maxPending,
    required this.cancellationLimit,
    this.cancellationConsumesMove,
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
  int delayFor(EntityId cargoId) => enabled ? delays[cargoId] ?? 0 : 0;
}

enum PendingTransferStatus { pending, completed, cancelled, failed }

/// A reference to cargo still owned by its original source, never another owner.
final class PendingCargoTransfer {
  const PendingCargoTransfer({
    required this.id,
    this.areaId,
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
  });
  final EntityId id, cargoId, shipId, pointId;
  final EntityId? areaId;
  final int sequence, issuedTurn, completionTurn, reservedCapacity;
  final CargoAddress source;
  final num reservedWeight;
  final PendingTransferStatus status;
  PendingCargoTransfer withStatus(PendingTransferStatus value) =>
      PendingCargoTransfer(
        id: id,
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
  bool isLocked(EntityId cargoId) =>
      pending.any((operation) => operation.cargoId == cargoId);
  Map<EntityId, ShipReservation> get reservations {
    final result = <EntityId, ShipReservation>{};
    for (final operation in pending) {
      final previous = result[operation.shipId] ?? const ShipReservation(0, 0);
      result[operation.shipId] = ShipReservation(
        previous.capacity + operation.reservedCapacity,
        previous.weight + operation.reservedWeight,
      );
    }
    return Map.unmodifiable(result);
  }
}
