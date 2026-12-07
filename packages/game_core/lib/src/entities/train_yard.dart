import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';
import 'physical_access.dart';
import 'physical_arena.dart';
import 'train.dart';

/// Explicit physical dependency across wagons. Historical endpoints remain as
/// removal receipts; only two live active endpoints participate in access.
final class ArenaBlocker {
  const ArenaBlocker({required this.cargoId, required this.blockerId});
  final EntityId cargoId, blockerId;
}

/// Derived ownership view, never an independent mutable location registry.
final class CargoSource {
  const CargoSource({
    required this.train,
    required this.wagon,
    required this.wagonIndex,
    required this.cargoId,
    this.cargo,
  });
  final Train train;
  final Wagon wagon;
  final int wagonIndex;
  final EntityId cargoId;
  final CargoContainer? cargo;
  bool get isRemoved => cargo == null;
}

final class TrainYard {
  TrainYard({
    Iterable<Train> trains = const [],
    Iterable<ArenaBlocker> blockers = const [],
    this.physicalIndex,
  }) : trains = immutableUniqueById(trains, (t) => t.id, 'trains'),
       blockers = List.unmodifiable(blockers) {
    final wagons = <EntityId>{};
    final cargo = <EntityId>{};
    for (final train in this.trains) {
      for (final wagon in train.wagons) {
        if (!wagons.add(wagon.id))
          throw ArgumentError('Wagon belongs to multiple trains.');
        for (final id in [
          ...wagon.cargo.map((item) => item.id),
          ...wagon.removedCargoIds,
        ]) {
          if (!cargo.add(id))
            throw ArgumentError(
              'Cargo identity belongs to multiple wagons or trains.',
            );
        }
      }
    }
    final sources = <EntityId, CargoSource>{};
    for (final train in this.trains) {
      for (var i = 0; i < train.wagons.length; i++) {
        final wagon = train.wagons[i];
        final live = {for (final c in wagon.cargo) c.id: c};
        for (final id in [...live.keys, ...wagon.removedCargoIds]) {
          sources[id] = CargoSource(
            train: train,
            wagon: wagon,
            wagonIndex: i,
            cargoId: id,
            cargo: live[id],
          );
        }
      }
    }
    _sources = Map.unmodifiable(sources);
    final physical = physicalIndex;
    if (physical != null) {
      // The authored layout includes future wagons and removal receipts.
      // Only arrived, live cargo occupies the physical board.
      if (this.blockers.isNotEmpty ||
          sources.length != physical.geometry.placements.length ||
          !physical.geometry.placements.keys.every(sources.containsKey)) {
        throw ArgumentError('Incompatible physical yard inventory or policy');
      }
      for (final train in this.trains) {
        if (train.flowPolicy.isSequential &&
            (train.notArrivedWagons.any((w) => w.isEmpty) ||
                (train.notArrivedWagons.isNotEmpty &&
                    train.activeWagons.every(
                      (w) => w.isEmpty && w.removedCargoIds.isEmpty,
                    )))) {
          throw ArgumentError('Physical wagon flow cannot stall on arrival');
        }
      }
      for (final source in sources.values) {
        // Cross-wagon supports are safe on the all-at-start board. If either
        // train has sequential arrivals, a support must share its wagon so
        // that activation cannot create a floating load or use a removed base.
        for (final supportId in physical.geometry.supports[source.cargoId]!) {
          final support = sources[supportId]!;
          if (support.wagon.id != source.wagon.id &&
              (source.train.flowPolicy.isSequential ||
                  support.train.flowPolicy.isSequential)) {
            throw ArgumentError('Sequential physical support crosses wagons');
          }
        }
        if (source.isRemoved) continue;
        final access = source.wagon.accessFor(source.cargoId)!;
        if (source.wagon.status == WagonStatus.departed ||
            access.blockedBy.isNotEmpty ||
            access.layer !=
                physical.geometry.placements[source.cargoId]!.layer) {
          throw ArgumentError('Incompatible physical cargo metadata');
        }
      }
      _physicalViews = physical.snapshot(
        sources.values
            .where((s) => !s.isRemoved && s.wagon.status == WagonStatus.active)
            .map((s) => s.cargoId),
      );
      // Legacy consumers expect a nonempty list iff a move is blocked.
      // Ordinary cargo needs one clear side. Mystery policy v2 needs both
      // clear sides before a move, preventing color leaks through targeting.
      _blocking = Map.unmodifiable({
        for (final e in _physicalViews.entries)
          e.key: List<EntityId>.unmodifiable(
            <EntityId>{
              ...e.value.overhead,
              if (!e.value.hasClearSide ||
                  physical.geometry.placements[e.key]!.isMystery)
                ...e.value.negativeSide,
              if (!e.value.hasClearSide ||
                  physical.geometry.placements[e.key]!.isMystery)
                ...e.value.positiveSide,
            }.toList()..sort((a, b) => a.value.compareTo(b.value)),
          ),
      });
      requireConsistentSizes(
        this.trains.expand((t) => t.wagons).expand((w) => w.cargo),
      );
      return;
    }
    _physicalViews = const {};
    final graph = <EntityId, Set<EntityId>>{
      for (final source in sources.values)
        if (source.cargo != null)
          source.cargoId: {
            ...source.wagon.accessFor(source.cargoId)!.blockedBy,
          },
    };
    final seen = <(EntityId, EntityId)>{};
    for (final edge in this.blockers) {
      final lower = sources[edge.cargoId], upper = sources[edge.blockerId];
      if (lower == null || upper == null) {
        throw WagonDataException(WagonDataIssue.unknownReference);
      }
      if (edge.cargoId == edge.blockerId) {
        throw WagonDataException(WagonDataIssue.selfBlocking);
      }
      if (!seen.add((edge.cargoId, edge.blockerId)) ||
          lower.wagon.id == upper.wagon.id) {
        throw WagonDataException(WagonDataIssue.duplicateRelation);
      }
      if (lower.cargo == null || upper.cargo == null) continue;
      graph[edge.cargoId]!.add(edge.blockerId);
    }
    final pending = {for (final e in graph.entries) e.key: e.value.length};
    final dependents = <EntityId, List<EntityId>>{};
    for (final e in graph.entries) {
      for (final blocker in e.value) {
        dependents.putIfAbsent(blocker, () => []).add(e.key);
      }
    }
    final ready = [
      for (final e in pending.entries)
        if (e.value == 0) e.key,
    ];
    for (var i = 0; i < ready.length; i++) {
      for (final id in dependents[ready[i]] ?? <EntityId>[]) {
        pending[id] = pending[id]! - 1;
        if (pending[id] == 0) ready.add(id);
      }
    }
    if (ready.length != graph.length) {
      throw WagonDataException(WagonDataIssue.cyclicBlocking);
    }
    for (final edge in this.blockers) {
      final lower = sources[edge.cargoId]!, upper = sources[edge.blockerId]!;
      if (lower.cargo != null &&
          upper.cargo != null &&
          upper.wagon.accessFor(edge.blockerId)!.layer <=
              lower.wagon.accessFor(edge.cargoId)!.layer) {
        throw WagonDataException(WagonDataIssue.invalidLayout);
      }
    }
    _blocking = Map.unmodifiable({
      for (final e in graph.entries)
        e.key: List<EntityId>.unmodifiable(
          e.value
              .where(
                (id) =>
                    sources[id]!.wagon.id == sources[e.key]!.wagon.id ||
                    (sources[id]!.wagon.status == WagonStatus.active &&
                        sources[e.key]!.wagon.status == WagonStatus.active),
              )
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value)),
        ),
    });
    requireConsistentSizes(
      this.trains.expand((t) => t.wagons).expand((w) => w.cargo),
    );
  }
  final List<Train> trains;
  final List<ArenaBlocker> blockers;

  /// Opt-in immutable geometry. Legacy levels leave this null.
  final PhysicalObstructionIndex? physicalIndex;
  late final Map<EntityId, PhysicalAccessView> _physicalViews;
  PhysicalAccessView? physicalAccessFor(EntityId id) => _physicalViews[id];

  /// Mystery is authored; reveal is derived from committed active occupancy.
  /// Inactive wagons are not visible and removed cargo is no longer masked.
  bool isColorMasked(EntityId id) =>
      physicalIndex?.geometry.placements[id]?.isMystery == true &&
      _physicalViews[id]?.allClear == false;

  /// Presentation query only. Fully covered cargo stays owned by its wagon.
  bool isFullyOccluded(EntityId id) {
    final view = _physicalViews[id];
    return view != null &&
        view.overhead.isNotEmpty &&
        physicalIndex!.geometry.fullyCovered(id, view.overhead);
  }

  /// Include the complete authored geometry (even removed cargo) in the
  /// canonical state. No renderer coordinates or derived caches are serialized.
  Map<String, Object?>? get physicalLayoutData {
    final index = physicalIndex;
    if (index == null) return null;
    final geometry = index.geometry, p = geometry.profile;
    return {
      'geometryVersion': PhysicalArenaGeometry.version,
      'policyVersion': index.layoutPolicyVersion,
      'profile': {
        'width': p.size.width,
        'length': p.size.height,
        'layers': p.layerLimit,
        'difficulty': p.difficultyKey,
        'narrow': p.narrow,
        'covered': p.allowFullyCoveredCargo,
        'regions': [
          for (final r in p.usableRegions) [r.column, r.row, r.width, r.length],
        ],
      },
      'placements': [
        for (final item in geometry.placements.values)
          [
            item.cargoId.value,
            item.layer,
            item.footprint.origin.x,
            item.footprint.origin.y,
            item.footprint.longAxis.x,
            item.footprint.longAxis.y,
            item.footprint.sideAxis.x,
            item.footprint.sideAxis.y,
            if (item.isMystery) true,
          ],
      ],
    };
  }

  late final Map<EntityId, CargoSource> _sources;
  late final Map<EntityId, List<EntityId>> _blocking;
  List<EntityId> blockingCargoIds(EntityId id) => _blocking[id] ?? const [];
  List<Train> get activeTrains =>
      List.unmodifiable(trains.where((t) => t.activeWagons.isNotEmpty));
  Train? trainById(EntityId id) => trains.where((t) => t.id == id).firstOrNull;
  int get remainingCargoCount =>
      trains.fold(0, (total, t) => total + t.remainingCargoCount);
  int get remainingCapacityUnits =>
      totalCargoUnits(trains.expand((t) => t.wagons).expand((w) => w.cargo));
  int get activeCargoCount => trains
      .expand((t) => t.activeWagons)
      .fold(0, (total, w) => total + w.remainingCargoCount);

  CargoSource? sourceOf(EntityId id) => _sources[id];

  TrainYard replacing(Train train) {
    final previous = trainById(train.id);
    if (previous == null) throw ArgumentError('Unknown train identity.');
    if (identical(previous, train)) return this;
    return TrainYard(
      blockers: blockers,
      physicalIndex: physicalIndex,
      trains: trains.map((t) => t.id == train.id ? train : t),
    );
  }
}
