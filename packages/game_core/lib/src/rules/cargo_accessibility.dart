import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/train.dart';
import '../entities/train_yard.dart';

enum TrainOperationIssue {
  trainNotFound,
  wagonNotFound,
  cargoNotFound,
  invalidSourceRelation,
  alreadyRemoved,
  inactiveWagon,
  blocked,
}

final class CargoAccessResult {
  CargoAccessResult._(this.source, this.issue, Iterable<EntityId> blockers)
    : blockingCargoIds = List.unmodifiable(blockers);
  final CargoSource? source;
  final TrainOperationIssue? issue;
  final List<EntityId> blockingCargoIds;
  bool get isAccessible => issue == null && source?.cargo != null;
  bool get isInActiveWagon =>
      source?.cargo != null && source!.wagon.status == WagonStatus.active;
  bool get isVisible =>
      source?.wagon.accessFor(source!.cargoId)?.isVisible ?? false;
}

final class CargoAccessibility {
  const CargoAccessibility();
  CargoAccessResult inspect(
    TrainYard yard,
    EntityId cargoId, {
    EntityId? trainId,
    EntityId? wagonId,
  }) {
    if (trainId != null && yard.trainById(trainId) == null)
      return CargoAccessResult._(null, TrainOperationIssue.trainNotFound, []);
    if (wagonId != null) {
      final owner = yard.trains
          .where((t) => t.wagonById(wagonId) != null)
          .firstOrNull;
      if (owner == null)
        return CargoAccessResult._(null, TrainOperationIssue.wagonNotFound, []);
      if (trainId != null && owner.id != trainId)
        return CargoAccessResult._(
          null,
          TrainOperationIssue.invalidSourceRelation,
          [],
        );
    }
    final source = yard.sourceOf(cargoId);
    if (source == null)
      return CargoAccessResult._(null, TrainOperationIssue.cargoNotFound, []);
    if ((trainId != null && source.train.id != trainId) ||
        (wagonId != null && source.wagon.id != wagonId))
      return CargoAccessResult._(
        source,
        TrainOperationIssue.invalidSourceRelation,
        [],
      );
    if (source.isRemoved)
      return CargoAccessResult._(
        source,
        TrainOperationIssue.alreadyRemoved,
        [],
      );
    final blockers = source.wagon.accessFor(cargoId)!.blockedBy;
    if (source.wagon.status != WagonStatus.active)
      return CargoAccessResult._(
        source,
        TrainOperationIssue.inactiveWagon,
        blockers,
      );
    return CargoAccessResult._(
      source,
      blockers.isEmpty ? null : TrainOperationIssue.blocked,
      blockers,
    );
  }

  /// Train order, then wagon order, then cargo order; no hidden sorting.
  List<CargoSource> accessibleCargo(
    TrainYard yard, {
    EntityId? trainId,
    EntityId? wagonId,
  }) {
    final result = <CargoSource>[];
    for (final train in yard.trains) {
      if (trainId != null && train.id != trainId) continue;
      for (var i = 0; i < train.wagons.length; i++) {
        final wagon = train.wagons[i];
        if (wagon.status != WagonStatus.active ||
            (wagonId != null && wagon.id != wagonId))
          continue;
        for (final item in wagon.cargo) {
          if (wagon.accessFor(item.id)!.blockedBy.isEmpty)
            result.add(
              CargoSource(
                train: train,
                wagon: wagon,
                wagonIndex: i,
                cargoId: item.id,
                cargo: item,
              ),
            );
        }
      }
    }
    return List.unmodifiable(result);
  }

  List<CargoSource> newlyAccessibleCargo(
    TrainYard before,
    TrainYard after, {
    EntityId? trainId,
    EntityId? wagonId,
  }) {
    final previous = accessibleCargo(
      before,
      trainId: trainId,
      wagonId: wagonId,
    ).map((s) => s.cargoId).toSet();
    return List.unmodifiable(
      accessibleCargo(
        after,
        trainId: trainId,
        wagonId: wagonId,
      ).where((s) => !previous.contains(s.cargoId)),
    );
  }
}

final class CargoRemovalResult {
  CargoRemovalResult._({
    required this.yard,
    required this.selection,
    required Iterable<CargoSource> newlyAccessible,
    required this.wagonBecameEmpty,
  }) : newlyAccessible = List.unmodifiable(newlyAccessible);
  final TrainYard yard;
  final CargoAccessResult selection;
  final List<CargoSource> newlyAccessible;
  final bool wagonBecameEmpty;
  bool get isSuccess => selection.isAccessible;
  TrainOperationIssue? get issue => selection.issue;
  CargoContainer? get removedCargo =>
      isSuccess ? selection.source!.cargo : null;
}

/// Source-only proposal. Commit alongside a validated target in a future motor.
/// No ship/depot mutation, turn counting, wagon flow or delayed scheduling.
final class CargoRemoval {
  const CargoRemoval();
  CargoRemovalResult tryRemove(
    TrainYard yard, {
    required EntityId trainId,
    required EntityId wagonId,
    required EntityId cargoId,
  }) {
    const access = CargoAccessibility();
    final selection = access.inspect(
      yard,
      cargoId,
      trainId: trainId,
      wagonId: wagonId,
    );
    if (!selection.isAccessible)
      return CargoRemovalResult._(
        yard: yard,
        selection: selection,
        newlyAccessible: [],
        wagonBecameEmpty: false,
      );
    final source = selection.source!;
    final oldWagon = source.wagon;
    final nextWagon = Wagon(
      id: oldWagon.id,
      gridSize: oldWagon.gridSize,
      status: oldWagon.status,
      cargo: oldWagon.cargo.where((c) => c.id != cargoId),
      removedCargoIds: [...oldWagon.removedCargoIds, cargoId],
      access: oldWagon.access
          .where((a) => a.cargoId != cargoId)
          .map(
            (a) => WagonCargoAccess(
              cargoId: a.cargoId,
              isVisible: a.isVisible,
              blockedBy: a.blockedBy.where((id) => id != cargoId),
              position: a.position,
              layer: a.layer,
            ),
          ),
    );
    final train = source.train;
    final nextTrain = Train(
      id: train.id,
      flowPolicy: train.flowPolicy,
      wagons: train.wagons.map((w) => w.id == wagonId ? nextWagon : w),
    );
    final next = yard.replacing(nextTrain);
    return CargoRemovalResult._(
      yard: next,
      selection: selection,
      newlyAccessible: access.newlyAccessibleCargo(
        yard,
        next,
        trainId: trainId,
        wagonId: wagonId,
      ),
      wagonBecameEmpty: nextWagon.isEmpty,
    );
  }
}
