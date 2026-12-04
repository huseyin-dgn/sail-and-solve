import 'cargo_container.dart';
import 'cargo_transfer_state.dart';
import 'entity_id.dart';
import 'matching_rules.dart';
import 'model_validation.dart';

/// Explicit authoring policies. Only supported combinations can be constructed.
enum TransformationKind { merge, split, convert }

enum TransformationSource { activeWagon, storage, transferPoint, stationOutput }

enum TransformationOutputPolicy { stationBay }

enum TransformationOutputTransport { immediate }

enum TransformationGroupPolicy { independentOnly, completeGroupsToIndependent }

enum TransformationUndoPolicy { preserveSpentRights }

final class TransformationOutputSpec {
  const TransformationOutputSpec({
    required this.size,
    required this.properties,
  });
  final CargoSize size;
  final CargoProperties properties;
}

final class TransformationRecipe {
  TransformationRecipe({
    required this.id,
    required this.version,
    required this.kind,
    required Iterable<EntityId> inputConditionIds,
    required Iterable<TransformationOutputSpec> outputs,
    required this.rightCost,
    required this.requiredCapacity,
    required Iterable<TransformationSource> sources,
    required this.outputPolicy,
    required this.outputTransport,
    required this.groupPolicy,
    required this.consumeMove,
    required this.advanceTurn,
    required this.visibility,
  }) : inputConditionIds = List.unmodifiable(inputConditionIds),
       outputs = List.unmodifiable(outputs),
       sources = Set.unmodifiable(sources) {
    final n = this.inputConditionIds.length, m = this.outputs.length;
    if (version <= 0 ||
        rightCost <= 0 ||
        requiredCapacity <= 0 ||
        this.sources.isEmpty ||
        (kind == TransformationKind.merge && (n < 2 || m != 1)) ||
        (kind == TransformationKind.split && (n != 1 || m < 2)) ||
        (kind == TransformationKind.convert && (n != 1 || m != 1))) {
      throw ArgumentError('Invalid transformation recipe');
    }
    if (groupPolicy == TransformationGroupPolicy.completeGroupsToIndependent &&
        (kind != TransformationKind.merge ||
            n > 3 ||
            this.sources.length != 1 ||
            !this.sources.contains(TransformationSource.activeWagon))) {
      throw ArgumentError(
        'Whole-group transformation requires explicit wagon merge',
      );
    }
    for (final output in this.outputs) {
      if (output.properties.colorId == null ||
          output.properties.categoryId == null) {
        throw ArgumentError('Output properties must be fully authored');
      }
    }
  }
  final EntityId id;
  final int version;
  final TransformationKind kind;

  /// Ordered slots referencing the existing matching catalog, not a parallel matcher.
  final List<EntityId> inputConditionIds;
  final List<TransformationOutputSpec> outputs;
  final int rightCost, requiredCapacity;
  final Set<TransformationSource> sources;
  final TransformationOutputPolicy outputPolicy;
  final TransformationOutputTransport outputTransport;
  final TransformationGroupPolicy groupPolicy;
  final bool consumeMove, advanceTurn;
  final MatchVisibility visibility;
}

final class TransformationStation {
  TransformationStation({
    required this.id,
    required this.enabled,
    required this.capacityUnits,
    required this.outputCapacityUnits,
    required this.rights,
    required Iterable<EntityId> recipeIds,
    required Iterable<EntityId> areaIds,
  }) : recipeIds = Set.unmodifiable(recipeIds),
       areaIds = Set.unmodifiable(areaIds) {
    if (capacityUnits <= 0 ||
        outputCapacityUnits <= 0 ||
        rights < 0 ||
        this.recipeIds.length != recipeIds.length ||
        this.areaIds.length != areaIds.length ||
        this.recipeIds.isEmpty)
      throw ArgumentError('Invalid transformation station');
  }
  final EntityId id;
  final bool enabled;

  /// Capacity units, never an implicit count/weight measure.
  final int capacityUnits, outputCapacityUnits, rights;
  final Set<EntityId> recipeIds, areaIds;
}

final class TransformationConfiguration {
  TransformationConfiguration({
    required this.enabled,
    required Iterable<TransformationRecipe> recipes,
    required Iterable<TransformationStation> stations,
    required this.candidateBudget,
    required this.undoPolicy,
  }) : recipes = immutableUniqueById(recipes, (r) => r.id, 'recipes'),
       stations = immutableUniqueById(stations, (s) => s.id, 'stations') {
    if (candidateBudget <= 0 ||
        (enabled && (this.recipes.isEmpty || this.stations.isEmpty)) ||
        (!enabled && (this.recipes.isNotEmpty || this.stations.isNotEmpty))) {
      throw ArgumentError('Invalid transformation configuration');
    }
    for (final station in this.stations) {
      for (final id in station.recipeIds) {
        final recipe = recipeById(id);
        if (recipe == null ||
            recipe.requiredCapacity > station.capacityUnits ||
            recipe.outputs.fold<int>(0, (n, o) => n + o.size.capacityUnits) >
                station.outputCapacityUnits) {
          throw ArgumentError('Invalid station recipe capacity/reference');
        }
      }
    }
    if (this.recipes.any(
      (r) => !this.stations.any((s) => s.recipeIds.contains(r.id)),
    )) {
      throw ArgumentError('Recipe has no station');
    }
  }
  final bool enabled;
  final List<TransformationRecipe> recipes;
  final List<TransformationStation> stations;
  final int candidateBudget;
  final TransformationUndoPolicy? undoPolicy;
  TransformationRecipe? recipeById(EntityId id) =>
      recipes.where((r) => r.id == id).firstOrNull;
  TransformationStation? stationById(EntityId id) =>
      stations.where((s) => s.id == id).firstOrNull;
}

final class TransformationOutput {
  const TransformationOutput({
    required this.cargo,
    required this.stationId,
    required this.areaId,
  });
  final CargoContainer cargo;
  final EntityId stationId;
  final EntityId? areaId;
}

/// Historical relationship only. Consumed cargo has no physical owner.
final class CargoTransformationRecord {
  CargoTransformationRecord({
    required this.id,
    required this.recipeId,
    required this.recipeVersion,
    required this.sequence,
    required this.stateVersion,
    required this.stationId,
    required this.areaId,
    required this.rightCost,
    required Iterable<EntityId> inputIds,
    required Iterable<CargoContainer> outputs,
    required Iterable<CargoAddress> sourceAddresses,
    required Iterable<EntityId> retiredGroupIds,
  }) : inputIds = List.unmodifiable(inputIds),
       outputs = List.unmodifiable(outputs),
       sourceAddresses = List.unmodifiable(sourceAddresses),
       retiredGroupIds = Set.unmodifiable(retiredGroupIds);
  final EntityId id, recipeId, stationId;
  final EntityId? areaId;
  final int recipeVersion, sequence, stateVersion, rightCost;
  final List<EntityId> inputIds;
  final List<CargoContainer> outputs;
  final List<CargoAddress> sourceAddresses;
  final Set<EntityId> retiredGroupIds;
}

final class CargoLineage {
  CargoLineage._(
    this.initialIds,
    this.records,
    this.cargoById,
    this.rootsById,
    this.liveIds,
    this.consumedIds, [
    this.archivedRecords = 0,
  ]);
  factory CargoLineage.initial(
    Iterable<CargoContainer> cargo, {
    int archivedRecords = 0,
  }) {
    if (archivedRecords < 0) throw ArgumentError('Invalid archived sequence');
    final items = immutableUniqueById(cargo, (c) => c.id, 'lineage roots');
    final ids = Set<EntityId>.unmodifiable(items.map((c) => c.id));
    return CargoLineage._(
      ids,
      const [],
      Map.unmodifiable({for (final c in items) c.id: c}),
      Map.unmodifiable({
        for (final id in ids) id: Set<EntityId>.unmodifiable([id]),
      }),
      ids,
      const {},
      archivedRecords,
    );
  }
  final Set<EntityId> initialIds, liveIds, consumedIds;
  final int archivedRecords;
  int get nextSequence => archivedRecords + records.length;
  final List<CargoTransformationRecord> records;
  final Map<EntityId, CargoContainer> cargoById;
  final Map<EntityId, Set<EntityId>> rootsById;
  CargoLineage append(CargoTransformationRecord record) {
    final inputs = record.inputIds.toSet(),
        outputs = record.outputs.map((c) => c.id).toSet();
    if (inputs.isEmpty ||
        outputs.isEmpty ||
        inputs.length != record.inputIds.length ||
        outputs.length != record.outputs.length ||
        !liveIds.containsAll(inputs) ||
        outputs.any(cargoById.containsKey) ||
        record.sequence != nextSequence ||
        record.recipeVersion <= 0 ||
        record.rightCost <= 0 ||
        record.sourceAddresses.length != inputs.length ||
        (records.isNotEmpty &&
            record.stateVersion <= records.last.stateVersion) ||
        records.any((r) => r.id == record.id) ||
        record.stateVersion <= 0) {
      throw ArgumentError(
        'Invalid lineage: duplicate, cyclic, consumed or orphan reference',
      );
    }
    final roots = Set<EntityId>.unmodifiable(
      inputs.expand((id) => rootsById[id]!),
    );
    return CargoLineage._(
      initialIds,
      List.unmodifiable([...records, record]),
      Map.unmodifiable({...cargoById, for (final c in record.outputs) c.id: c}),
      Map.unmodifiable({...rootsById, for (final id in outputs) id: roots}),
      Set.unmodifiable({...liveIds.difference(inputs), ...outputs}),
      Set.unmodifiable({...consumedIds, ...inputs}),
      archivedRecords,
    );
  }

  /// New Endless roots, never rebasing or completing existing descendants.
  CargoLineage addingRoots(Iterable<CargoContainer> items) {
    final list = immutableUniqueById(items, (c) => c.id, 'new lineage roots');
    if (list.any((c) => cargoById.containsKey(c.id)))
      throw ArgumentError('Duplicate lineage root');
    final ids = list.map((c) => c.id).toSet();
    return CargoLineage._(
      Set.unmodifiable({...initialIds, ...ids}),
      records,
      Map.unmodifiable({...cargoById, for (final c in list) c.id: c}),
      Map.unmodifiable({
        ...rootsById,
        for (final id in ids) id: Set<EntityId>.unmodifiable([id]),
      }),
      Set.unmodifiable({...liveIds, ...ids}),
      consumedIds,
      archivedRecords,
    );
  }

  /// Only whole settled components and a chronological record prefix may be
  /// archived. Sequence numbers never restart after compaction.
  CargoLineage withoutArchivedRoots(Set<EntityId> roots) {
    final ids = {
      for (final e in rootsById.entries)
        if (e.value.isNotEmpty && roots.containsAll(e.value)) e.key,
    };
    var prefix = 0;
    for (final r in records) {
      if (!r.inputIds.every(ids.contains) ||
          !r.outputs.every((o) => ids.contains(o.id)))
        break;
      prefix++;
    }
    if (records
        .skip(prefix)
        .any(
          (r) =>
              r.inputIds.any(ids.contains) ||
              r.outputs.any((o) => ids.contains(o.id)),
        )) {
      throw ArgumentError('Cannot archive non-prefix transformation history');
    }
    return CargoLineage._(
      Set.unmodifiable(initialIds.difference(roots)),
      List.unmodifiable(records.skip(prefix)),
      Map.unmodifiable({
        for (final e in cargoById.entries)
          if (!ids.contains(e.key)) e.key: e.value,
      }),
      Map.unmodifiable({
        for (final e in rootsById.entries)
          if (!ids.contains(e.key)) e.key: e.value,
      }),
      Set.unmodifiable(liveIds.difference(ids)),
      Set.unmodifiable(consumedIds.difference(ids)),
      archivedRecords + prefix,
    );
  }

  Set<EntityId> completedRoots(Set<EntityId> shipped) {
    final incomplete = <EntityId>{};
    for (final id in liveIds) {
      if (!shipped.contains(id)) incomplete.addAll(rootsById[id]!);
    }
    return Set.unmodifiable(initialIds.difference(incomplete));
  }
}

/// The bay is real bounded ownership; lineage is immutable historical data.
final class TransformationState {
  TransformationState({
    required this.lineage,
    required Map<EntityId, int> remainingRights,
    Iterable<TransformationOutput> outputs = const [],
  }) : remainingRights = Map.unmodifiable(remainingRights),
       outputs = List.unmodifiable(outputs) {
    if (remainingRights.values.any((n) => n < 0) ||
        this.outputs.map((e) => e.cargo.id).toSet().length !=
            this.outputs.length ||
        this.outputs.any((e) => !lineage.liveIds.contains(e.cargo.id))) {
      throw ArgumentError('Invalid transformation state');
    }
  }
  final CargoLineage lineage;
  final Map<EntityId, int> remainingRights;
  final List<TransformationOutput> outputs;
  TransformationState withOutputs(Iterable<TransformationOutput> value) =>
      TransformationState(
        lineage: lineage,
        remainingRights: remainingRights,
        outputs: value,
      );
}
