part of 'game_engine.dart';

/// Checkpoints close rewind history explicitly, as do refill/resume boundaries.
/// All live owners, pending work and spent rights are retained. Public callers
/// cannot hydrate a GameState; only the versioned journal invokes this codec.
Map<String, Object?> _checkpointData(GameState s) => {
  'schema': 1,
  if (s.runtime.settledMechanics.isNotEmpty)
    'settledMechanics': s.runtime.settledMechanics,
  'state': canonicalGameState(s),
  'policy': _checkpointPolicy(s.configuration),
};

Map<String, Object?> _checkpointPolicy(GameConfiguration c) {
  final m = c.matching.catalog,
      f = c.futureMove,
      l = c.linkedCargo,
      t = c.transformation,
      a = c.consequence;
  return {
    'initial': c.initialCargoIds.map((id) => id.value).toList(),
    'matching': {
      'colors': m.colorIds.map((id) => id.value).toList(),
      'categories': m.categoryIds.map((id) => id.value).toList(),
      'features': m.featureIds.map((id) => id.value).toList(),
      'sizes': m.sizeIds.map((id) => id.value).toList(),
      'concepts': m.conceptIds.map((id) => id.value).toList(),
      'relations': [
        for (final r in m.relations)
          [r.cargoConceptId.value, r.targetConceptId.value],
      ],
      'conditions': {
        for (final e in m.conditions.entries)
          e.key.value: _conditionData(e.value),
      },
    },
    'future': f == null
        ? null
        : {
            'enabled': f.enabled,
            'max': f.maxPending,
            'cancellations': f.cancellationLimit,
            'cost': f.cancellationConsumesMove,
            'balance': f.balanceReservationOrder?.name,
            'delays': {for (final e in f.delays.entries) e.key.value: e.value},
          },
    'linked': l == null
        ? null
        : {
            'enabled': l.enabled,
            'cost': l.cost == null
                ? null
                : [l.cost!.consumeMove, l.cost!.advanceTurn],
          },
    'transformation': t == null
        ? null
        : {
            'enabled': t.enabled,
            'budget': t.candidateBudget,
            'undo': t.undoPolicy?.name,
            'recipes': {for (final r in t.recipes) r.id.value: _recipeData(r)},
            'stations': [
              for (final st in t.stations)
                {
                  'id': st.id.value,
                  'enabled': st.enabled,
                  'capacity': st.capacityUnits,
                  'output': st.outputCapacityUnits,
                  'rights': st.rights,
                  'recipes': st.recipeIds.map((id) => id.value).toList(),
                  'areas': st.areaIds.map((id) => id.value).toList(),
                },
            ],
          },
    'consequence': a == null
        ? null
        : {
            'enabled': a.enabled,
            'storage': a.storagePolicy.name,
            'areas': [
              for (final ar in a.areas)
                {
                  'id': ar.id.value,
                  'trains': ar.trainIds.map((id) => id.value).toList(),
                  'docks': ar.loadingPointIds.map((id) => id.value).toList(),
                  'store': ar.storageId.value,
                  'points': ar.transferPointIds.map((id) => id.value).toList(),
                },
            ],
            'points': [
              for (final p in a.transferPoints)
                {
                  'id': p.id.value,
                  'from': p.fromAreaId.value,
                  'to': p.toAreaId.value,
                  'direction': p.direction.name,
                  'policy': p.policy.name,
                  'cost': _costData(p.cost),
                  'release': _costData(p.releaseCost),
                  'order': p.releaseOrder?.name,
                  'targets': p.releaseTargets?.name,
                  'direct': p.directTarget?.name,
                },
            ],
          },
  };
}

List<EntityId> _checkpointIds(Object? values) =>
    (values as List).cast<String>().map(EntityId.new).toList();
Map<EntityId, int> _checkpointIntegers(Object? value) => {
  for (final e in (value as Map).entries)
    EntityId(e.key as String): e.value as int,
};
MatchExpression _checkpointExpression(List e) => switch (e.first as String) {
  'color' => ColorMatch(EntityId(e[1] as String)),
  'category' => CategoryMatch(EntityId(e[1] as String)),
  'feature' => FeatureMatch(EntityId(e[1] as String)),
  'size' => SizeMatch(EntityId(e[1] as String)),
  'concept' => ConceptMatch(EntityId(e[1] as String)),
  'weight' => WeightMatch(minimum: e[1] as num?, maximum: e[2] as num?),
  'units' => CapacityUnitsMatch(minimum: e[1] as int?, maximum: e[2] as int?),
  'all' || 'any' => CombinedMatch(
    combination: MatchCombination.values.byName(e.first as String),
    children: e.skip(1).map((x) => _checkpointExpression(x as List)),
  ),
  _ => throw const EndlessSnapshotException('checkpointExpression'),
};
CargoProperties _checkpointProperties(List values) => CargoProperties(
  colorId: values[0] == null ? null : EntityId(values[0] as String),
  categoryId: values[1] == null ? null : EntityId(values[1] as String),
  wordId: values[2] == null ? null : EntityId(values[2] as String),
  featureIds: _checkpointIds(values[3]),
);
CargoContainer _checkpointCargo(
  Map c, [
  Map<EntityId, CargoContainer>? registry,
]) {
  final candidate = CargoContainer(
    id: EntityId(c['id'] as String),
    size: CargoSize(
      id: EntityId(c['size'] as String),
      capacityUnits: c['units'] as int,
      weight: c['weight'] as num,
    ),
    sourceWagonId: c['source'] == null ? null : EntityId(c['source'] as String),
    properties: _checkpointProperties([
      c['color'],
      c['category'],
      c['word'],
      c['features'],
    ]),
  );
  final old = registry?[candidate.id];
  if (old != null) {
    if (old.size.id != candidate.size.id ||
        old.capacityUnits != candidate.capacityUnits ||
        old.weight != candidate.weight ||
        old.sourceWagonId != candidate.sourceWagonId ||
        old.properties.colorId != candidate.properties.colorId ||
        old.properties.categoryId != candidate.properties.categoryId ||
        old.properties.wordId != candidate.properties.wordId ||
        old.properties.featureIds.length !=
            candidate.properties.featureIds.length ||
        !old.properties.featureIds.containsAll(candidate.properties.featureIds))
      throw const EndlessSnapshotException('checkpointCargoIdentity');
    return old;
  }
  registry?[candidate.id] = candidate;
  return candidate;
}

TransformationRecipe _checkpointRecipe(String id, List r) =>
    TransformationRecipe(
      id: EntityId(id),
      version: r[0] as int,
      kind: TransformationKind.values.byName(r[1] as String),
      inputConditionIds: _checkpointIds(r[2]),
      rightCost: r[3] as int,
      requiredCapacity: r[4] as int,
      outputs: (r[5] as List).map(
        (o) => TransformationOutputSpec(
          size: CargoSize(
            id: EntityId(o[0] as String),
            capacityUnits: o[1] as int,
            weight: o[2] as num,
          ),
          properties: _checkpointProperties((o as List).sublist(3)),
        ),
      ),
      sources: (r[6] as List).map(
        (s) => TransformationSource.values.byName(s as String),
      ),
      groupPolicy: TransformationGroupPolicy.values.byName(r[7] as String),
      outputPolicy: TransformationOutputPolicy.values.byName(r[8] as String),
      outputTransport: TransformationOutputTransport.values.byName(
        r[9] as String,
      ),
      consumeMove: r[10] as bool,
      advanceTurn: r[11] as bool,
      visibility: MatchVisibility.values.byName(r[12] as String),
    );
ConsequenceActionCost? _checkpointCost(Object? value) => value == null
    ? null
    : ConsequenceActionCost(
        consumeMove: (value as List)[0] as bool,
        advanceTurn: value[1] as bool,
      );
Ship _checkpointShip(Map value, Map<EntityId, CargoContainer> registry) {
  final items = (value['cargo'] as List)
      .map((c) => _checkpointCargo(c as Map, registry))
      .toList();
  final b = value['balance'] as Map?;
  final balance = b == null
      ? null
      : CargoBalanceState.restore(
          CargoBalanceConfiguration(
            loadingOrder: (b['order'] as List).map(
              (s) => CargoRegion.values.byName(s as String),
            ),
            frontRearTolerance: b['frontRear'] as num,
            leftRightTolerance: b['leftRight'] as num,
            manualPlacement: b['manual'] == true,
            vacancyPolicy: b['vacancy'] == null
                ? null
                : CargoBalanceVacancyPolicy.values.byName(
                    b['vacancy'] as String,
                  ),
          ),
          items,
          _checkpointIntegers(b['sequences']),
          b['next'] as int,
          regions: b['manual'] == true
              ? {
                  for (final e in (b['assignments'] as Map).entries)
                    EntityId(e.key as String): CargoRegion.values.byName(
                      e.value as String,
                    ),
                }
              : null,
        );
  final ship = Ship.restored(
    id: EntityId(value['id'] as String),
    capacity: ShipCapacity(
      totalUnits: value['capacity'] as int,
      maxWeight: value['weight'] as num,
      targetUnits: value['target'] as int,
    ),
    loadedCargo: items,
    acceptanceConditionIds: _checkpointIds(value['accepts']),
    acceptanceCombination: value['combination'] == null
        ? null
        : MatchCombination.values.byName(value['combination'] as String),
    departureConditionIds: _checkpointIds(value['departure']),
    balance: balance,
  );
  if (b != null &&
      jsonEncode({
            for (final e in ship.balance!.assignments.entries)
              e.key.value: e.value.name,
          }) !=
          jsonEncode(b['assignments'])) {
    throw const EndlessSnapshotException('checkpointBalance');
  }
  return ship;
}

GameState _readCheckpoint(Object? value, GameConfiguration trusted) {
  if (value is! Map || value['schema'] != 1)
    throw const EndlessSnapshotException('checkpointSchema');
  final registry = <EntityId, CargoContainer>{};
  CargoContainer readCargo(Map c) => _checkpointCargo(c, registry);
  final d = value['state'] as Map, p = value['policy'] as Map;
  final physicalExpected = trusted.initialTransfer.yard.physicalIndex != null;
  if (d.containsKey('physicalLayout') != physicalExpected) {
    throw const EndlessSnapshotException('checkpointPhysicalPolicy');
  }
  if ((d['historyLength'] as int) != 0 || d['checkpoint'] != null)
    throw const EndlessSnapshotException('checkpointHistoryBarrier');
  final m = p['matching'] as Map;
  final matching = CargoMatchingEngine(
    MatchingCatalog(
      colorIds: _checkpointIds(m['colors']),
      categoryIds: _checkpointIds(m['categories']),
      featureIds: _checkpointIds(m['features']),
      sizeIds: _checkpointIds(m['sizes']),
      conceptIds: _checkpointIds(m['concepts']),
      relations: (m['relations'] as List).map(
        (r) => SemanticRelation(
          cargoConceptId: EntityId(r[0] as String),
          targetConceptId: EntityId(r[1] as String),
        ),
      ),
      conditions: [
        for (final e in (m['conditions'] as Map).entries)
          MatchCondition(
            id: EntityId(e.key as String),
            visibility: MatchVisibility.values.byName(e.value[0] as String),
            hintId: e.value[1] == null ? null : EntityId(e.value[1] as String),
            expression: _checkpointExpression(e.value[2] as List),
          ),
      ],
    ),
  );
  final ar = p['consequence'] as Map?;
  final consequence = ar == null
      ? null
      : ConsequenceConfiguration(
          enabled: ar['enabled'] as bool,
          storagePolicy: ConsequenceStoragePolicy.values.byName(
            ar['storage'] as String,
          ),
          areas: (ar['areas'] as List).map(
            (a) => CargoArea(
              id: EntityId(a['id'] as String),
              trainIds: _checkpointIds(a['trains']),
              loadingPointIds: _checkpointIds(a['docks']),
              storageId: EntityId(a['store'] as String),
              transferPointIds: _checkpointIds(a['points']),
            ),
          ),
          transferPoints: (ar['points'] as List).map(
            (x) => AreaTransferPoint(
              id: EntityId(x['id'] as String),
              fromAreaId: EntityId(x['from'] as String),
              toAreaId: EntityId(x['to'] as String),
              direction: AreaTransferDirection.values.byName(
                x['direction'] as String,
              ),
              policy: AreaTransferPolicy.values.byName(x['policy'] as String),
              cost: _checkpointCost(x['cost']),
              releaseCost: _checkpointCost(x['release']),
              releaseOrder: x['order'] == null
                  ? null
                  : TransferReleaseOrder.values.byName(x['order'] as String),
              releaseTargets: x['targets'] == null
                  ? null
                  : TransferReleaseTargets.values.byName(
                      x['targets'] as String,
                    ),
              directTarget: x['direct'] == null
                  ? null
                  : DirectTransferTarget.values.byName(x['direct'] as String),
            ),
          ),
        );
  final yard = TrainYard(
    physicalIndex: physicalExpected
        ? const PhysicalLayoutCodec().decode(d['physicalLayout'])
        : null,
    trains: (d['trains'] as List).map(
      (t) => Train(
        id: EntityId(t['id'] as String),
        flowPolicy: t['limit'] == null
            ? const WagonFlowPolicy.allAtStart()
            : WagonFlowPolicy.sequential(activeWagonLimit: t['limit'] as int),
        wagons: (t['wagons'] as List).map(
          (w) => Wagon(
            id: EntityId(w['id'] as String),
            status: WagonStatus.values.byName(w['status'] as String),
            cargo: (w['cargo'] as List).map((c) => readCargo(c as Map)),
            removedCargoIds: _checkpointIds(w['removed']),
            access: (w['access'] as List).map(
              (a) => WagonCargoAccess(
                cargoId: EntityId(a['id'] as String),
                isVisible: a['visible'] as bool,
                blockedBy: _checkpointIds(a['blockers']),
                layer: a['layer'] as int,
                position: a['column'] == null
                    ? null
                    : GridPosition(
                        column: a['column'] as int,
                        row: a['row'] as int,
                      ),
              ),
            ),
          ),
        ),
      ),
    ),
    blockers: (d['blockers'] as List).map(
      (e) => ArenaBlocker(
        cargoId: EntityId(e[0] as String),
        blockerId: EntityId(e[1] as String),
      ),
    ),
  );
  final fleet = ShipFleet(
    loadingPoints: (d['docks'] as List).map(
      (p) => LoadingPoint(
        id: EntityId(p['id'] as String),
        ship: p['ship'] == null
            ? null
            : _checkpointShip(p['ship'] as Map, registry),
      ),
    ),
    queue: ShipQueue(
      ships: (d['queue'] as List).map(
        (s) => _checkpointShip(s as Map, registry),
      ),
    ),
    departedShips: (d['departed'] as List).map(
      (s) => _checkpointShip(s as Map, registry),
    ),
  );
  TemporaryStorage store(Map s) => TemporaryStorage(
    id: EntityId(s['id'] as String),
    capacity: s['capacity'] as int,
    cargo: (s['cargo'] as List).map((c) => readCargo(c as Map)),
  );
  final stores = (d['stores'] as List).map((s) => store(s as Map)).toList();
  final tr = d['transformation'] as Map?;
  TransformationState? transformationState;
  if (tr != null) {
    final all = {
      for (final c in tr['all'] as List)
        EntityId(c['id'] as String): readCargo(c as Map),
    };
    var lineage = CargoLineage.initial(
      _checkpointIds(tr['roots']).map((id) => all[id]!),
      archivedRecords: tr['archivedRecords'] as int? ?? 0,
    );
    for (final r in tr['records'] as List) {
      lineage = lineage.append(
        CargoTransformationRecord(
          id: EntityId(r['id'] as String),
          recipeId: EntityId(r['recipe'] as String),
          recipeVersion: r['recipeVersion'] as int,
          sequence: r['sequence'] as int,
          stateVersion: r['version'] as int,
          stationId: EntityId(r['station'] as String),
          areaId: r['area'] == null ? null : EntityId(r['area'] as String),
          rightCost: r['cost'] as int,
          inputIds: _checkpointIds(r['inputs']),
          outputs: (r['outputs'] as List).map((c) => readCargo(c as Map)),
          sourceAddresses: (r['sources'] as List).map(
            (a) => _readAddress(a as Map),
          ),
          retiredGroupIds: _checkpointIds(r['retired']),
        ),
      );
    }
    transformationState = TransformationState(
      lineage: lineage,
      remainingRights: _checkpointIntegers(tr['rights']),
      outputs: (tr['outputs'] as List).map(
        (o) => TransformationOutput(
          cargo: readCargo(o['cargo'] as Map),
          stationId: EntityId(o['station'] as String),
          areaId: o['area'] == null ? null : EntityId(o['area'] as String),
        ),
      ),
    );
  }
  final transfer = CargoTransferState(
    yard: yard,
    fleet: fleet,
    storage: stores.first,
    remainingRetrievals: d['retrieval'] as int,
    transformation: transformationState,
    consequence: consequence == null
        ? null
        : ConsequenceCargoState(
            configuration: consequence,
            additionalStorages: stores.skip(1),
            cargo: (d['held'] as List).map(
              (h) => TransferPointCargo(
                cargo: readCargo(h['cargo'] as Map),
                pointId: EntityId(h['point'] as String),
                areaId: EntityId(h['area'] as String),
              ),
            ),
          ),
  );
  final pr = d['profile'] as Map?;
  final profile = pr == null
      ? null
      : ArenaProfile(
          size: GridSize(
            width: pr['width'] as int,
            height: pr['length'] as int,
          ),
          layerLimit: pr['layers'] as int,
          difficultyKey: pr['difficulty'] as String,
          narrow: pr['narrow'] as bool,
          allowFullyCoveredCargo: pr['covered'] as bool,
          usableRegions: (pr['regions'] as List).map(
            (r) => ArenaRegion(
              column: r[0] as int,
              row: r[1] as int,
              width: r[2] as int,
              length: r[3] as int,
            ),
          ),
        );
  final f = p['future'] as Map?,
      l = p['linked'] as Map?,
      tf = p['transformation'] as Map?;
  final configuration = GameConfiguration._checkpoint(
    trusted,
    initialTransfer: transfer,
    initialCargoIds: Set.unmodifiable(_checkpointIds(p['initial'])),
    arenaProfile: profile,
    matching: matching,
    futureMove: f == null
        ? null
        : FutureMoveConfiguration(
            enabled: f['enabled'] as bool,
            delays: _checkpointIntegers(f['delays']),
            maxPending: f['max'] as int,
            cancellationLimit: f['cancellations'] as int,
            cancellationConsumesMove: f['cost'] as bool?,
            balanceReservationOrder: f['balance'] == null
                ? null
                : CargoBalanceReservationOrder.values.byName(
                    f['balance'] as String,
                  ),
          ),
    linkedCargo: l == null
        ? null
        : LinkedCargoConfiguration(
            enabled: l['enabled'] as bool,
            cost: l['cost'] == null
                ? null
                : LinkedCargoCost(
                    consumeMove: l['cost'][0] as bool,
                    advanceTurn: l['cost'][1] as bool,
                  ),
            groups: (d['groups'] as List).map(
              (g) => LinkedCargoGroup(
                id: EntityId(g['id'] as String),
                memberIds: _checkpointIds(g['members']),
                initialWagonId: EntityId(g['wagon'] as String),
                delayTurns: g['delay'] as int?,
                rules: LinkedCargoRules(
                  colorId: EntityId(g['color'] as String),
                  categoryId: EntityId(g['category'] as String),
                ),
              ),
            ),
          ),
    transformation: tf == null
        ? null
        : TransformationConfiguration(
            enabled: tf['enabled'] as bool,
            candidateBudget: tf['budget'] as int,
            undoPolicy: tf['undo'] == null
                ? null
                : TransformationUndoPolicy.values.byName(tf['undo'] as String),
            recipes: [
              for (final e in (tf['recipes'] as Map).entries)
                _checkpointRecipe(e.key as String, e.value as List),
            ],
            stations: (tf['stations'] as List).map(
              (st) => TransformationStation(
                id: EntityId(st['id'] as String),
                enabled: st['enabled'] as bool,
                capacityUnits: st['capacity'] as int,
                outputCapacityUnits: st['output'] as int,
                rights: st['rights'] as int,
                recipeIds: _checkpointIds(st['recipes']),
                areaIds: _checkpointIds(st['areas']),
              ),
            ),
          ),
  );
  final future = d['future'] as Map;
  PendingCargoMember member(Map v) => PendingCargoMember(
    cargoId: EntityId(v['cargo'] as String),
    source: _readAddress(v['source'] as Map),
    shipId: EntityId(v['ship'] as String),
    pointId: EntityId(v['point'] as String),
    areaId: v['area'] == null ? null : EntityId(v['area'] as String),
    reservedCapacity: v['capacity'] as int,
    reservedWeight: v['weight'] as num,
    balanceReservation: v['position'] == null
        ? null
        : CargoBalanceReservation(
            v['position'] as int,
            CargoRegion.values.byName(v['region'] as String),
          ),
  );
  final pending = FutureMoveState(
    cancellationsRemaining: future['cancellations'] as int,
    nextSequence: future['next'] as int,
    operations: (future['operations'] as List).map((o) {
      final members = (o['members'] as List)
              .map((m) => member(m as Map))
              .toList(),
          first = members.first;
      return PendingCargoTransfer(
        id: EntityId(o['id'] as String),
        groupId: o['group'] == null ? null : EntityId(o['group'] as String),
        sequence: o['sequence'] as int,
        issuedTurn: o['issued'] as int,
        completionTurn: o['completion'] as int,
        status: PendingTransferStatus.values.byName(o['status'] as String),
        cargoId: first.cargoId,
        source: first.source,
        shipId: first.shipId,
        pointId: first.pointId,
        areaId: first.areaId,
        reservedCapacity: first.reservedCapacity,
        reservedWeight: first.reservedWeight,
        balanceReservation: first.balanceReservation,
        additionalMembers: members.skip(1),
      );
    }),
  );
  final a = d['assistance'] as Map, e = d['endless'] as Map;
  final settled = Map<String, int>.from(
    (value['settledMechanics'] ?? const <String, int>{}) as Map,
  );
  if (settled.length > 7 ||
      settled.entries.any(
        (x) =>
            ![
              'futureMove',
              'consequence',
              'linkedCargo',
              'cargoBalance',
              'cargoTransformation',
              'balancedShips',
              'storageUses',
            ].contains(x.key) ||
            x.value < 0 ||
            x.value > 1000000000000,
      )) {
    throw const EndlessSnapshotException('settledMechanics');
  }
  final runtime = SessionRuntime(
    settledMechanics: Map.unmodifiable(settled),
    paidHints: a['paidHints'] as int? ?? 0,
    archive: e['archive'] == null
        ? const EndlessArchiveTotals()
        : EndlessArchiveTotals(
            shipped: e['archive']['shipped'] as int,
            goals: e['archive']['goals'] as int,
            ships: e['archive']['ships'] as int,
            waves: e['archive']['waves'] as int,
          ),
    used: {
      for (final x in (a['used'] as Map).entries)
        AssistanceKind.values.byName(x.key as String): x.value as int,
    },
    mechanics: Map<String, int>.from(a['mechanics'] as Map),
    extraMoves: a['moves'] as int,
    extraMilliseconds: a['milliseconds'] as int,
    undoUsed: a['undos'] as int,
    checkpointsUsed: a['checkpoints'] as int,
    sequence: e['sequence'] as int,
    stage: e['stage'] as int,
    ended: e['ended'] as bool,
    endlessIssue: e['issue'] == null
        ? null
        : EndlessContentIssue.values.byName(e['issue'] as String),
    waveRoots: (e['waveRoots'] as List)
        .map((r) => Set<EntityId>.unmodifiable(_checkpointIds(r)))
        .toList(),
    placements: (d['placements'] as List)
        .map(
          (p) => EndlessPlacement(
            cargoId: EntityId(p['cargo'] as String),
            column: p['column'] as int,
            row: p['row'] as int,
            layer: p['layer'] as int,
            width: p['width'] as int,
            length: p['length'] as int,
            vertical: p['vertical'] as bool,
            height: p['height'] as int,
          ),
        )
        .toList(),
  );
  var state = GameState._(
    configuration: configuration,
    transfer: transfer,
    futureMoves: pending,
    runtime: runtime,
    sessionId: EntityId(d['session'] as String),
    activeElapsedMilliseconds: d['elapsed'] as int,
    turn: d['turn'] as int,
    movesUsed: d['moves'] as int,
    version: d['version'] as int,
    status: GameSessionStatus.values.byName(d['status'] as String),
    undoRemaining: d['undo'] as int,
    history: null,
    undoBarrierVersion: d['barrier'] as int?,
    checkpoint: null,
    checkpointRestoresUsed: d['restores'] as int,
    lineage: Object(),
    requiresTransferVersion: d['requiresVersion'] as bool,
  );
  if (state.isTerminal)
    state = _runtimeCopy(
      state,
      outcome: const GameOutcomeEvaluator().evaluate(
        _runtimeCopy(state, status: GameSessionStatus.active),
      ),
    );
  for (final ship in fleet.knownShips) {
    if (matching.validateShip(ship) != null)
      throw const EndlessSnapshotException('checkpointMatching');
  }
  for (final cargo in transfer.allCargo) {
    if (matching.validateCargoIdentities(cargo).isNotEmpty)
      throw const EndlessSnapshotException('checkpointCargo');
  }
  if (physicalExpected) _validatePhysicalCheckpoint(state, trusted);
  _validateCheckpointState(state);
  if (jsonEncode(canonicalGameState(state)) != jsonEncode(d) ||
      jsonEncode(_checkpointPolicy(configuration)) != jsonEncode(p))
    throw const EndlessSnapshotException('checkpointMismatch');
  return state;
}

void _validateCheckpointState(GameState s) {
  final p = s.configuration.endless!, r = s.runtime, archive = r.archive;
  if ([
        s.version,
        s.turn,
        s.movesUsed,
        s.activeElapsedMilliseconds,
        s.undoRemaining,
        s.checkpointRestoresUsed,
        r.extraMoves,
        r.extraMilliseconds,
        r.undoUsed,
        r.checkpointsUsed,
        r.sequence,
        r.stage,
        archive.shipped,
        archive.goals,
        archive.ships,
        archive.waves,
      ].any((n) => n < 0) ||
      r.stage >= p.stages.length ||
      s.undoRemaining > s.configuration.undoLimit ||
      s.transfer.yard.remainingCargoCount > p.activeCargoLimit ||
      s.transfer.yard.remainingCapacityUnits > p.arenaCapacityUnits ||
      s.transfer.fleet.queue.ships.length > p.queueLimit ||
      r.used.entries.any(
        (e) =>
            e.value < 0 ||
            e.value >
                (s.configuration.assistance?.grants[e.key]?.uses ?? 0) +
                    (e.key == AssistanceKind.hint ? r.paidHints : 0),
      ) ||
      r.paidHints < 0 ||
      r.paidHints > (s.configuration.assistance?.paidHintLimit ?? 0) ||
      r.paidHints > (r.used[AssistanceKind.hint] ?? 0) ||
      r.mechanics.values.any((v) => v < 0) ||
      r.settledMechanics.entries.any(
        (e) =>
            e.key != 'storageUses' &&
            e.value >
                (e.key == 'balancedShips'
                    ? _totalShips(s)
                    : r.mechanics[e.key] ?? 0),
      ) ||
      r.extraMoves >
          (s.configuration.assistance?.grants[AssistanceKind.moves]?.maximum ??
              0) ||
      r.extraMilliseconds >
          (s.configuration.assistance?.grants[AssistanceKind.time]?.maximum ??
              0)) {
    throw const EndlessSnapshotException('checkpointCounters');
  }
  final ids = <EntityId>{}, sequences = <int>{}, locked = <EntityId>{};
  for (final op in s.futureMoves.operations) {
    if (!ids.add(op.id) ||
        !sequences.add(op.sequence) ||
        op.sequence < 0 ||
        op.sequence >= s.futureMoves.nextSequence ||
        op.issuedTurn < 0 ||
        op.completionTurn <= op.issuedTurn)
      throw const EndlessSnapshotException('checkpointFutureSequence');
    if (op.status != PendingTransferStatus.pending) continue;
    if (s.configuration.futureMove?.enabled != true ||
        op.completionTurn <= s.turn)
      throw const EndlessSnapshotException('checkpointPending');
    for (final m in op.members) {
      final cargo = s.transfer.locate(m.cargoId),
          point = s.transfer.fleet.pointForShip(m.shipId);
      if (cargo == null ||
          cargo.address != m.source ||
          !locked.add(m.cargoId) ||
          point?.id != m.pointId ||
          cargo.cargo.capacityUnits != m.reservedCapacity ||
          cargo.cargo.weight != m.reservedWeight) {
        throw const EndlessSnapshotException('checkpointReservation');
      }
    }
  }
  if (s.futureMoves.cancellationsRemaining < 0 ||
      s.futureMoves.nextSequence < 0 ||
      s.futureMoves.pending.length >
          (s.configuration.futureMove?.maxPending ?? 0))
    throw const EndlessSnapshotException('checkpointFutureBudget');
  for (final e in s.futureMoves.reservations.entries) {
    final ship = s.transfer.fleet.shipById(e.key);
    if (ship == null ||
        ship.remainingCapacity < e.value.capacity ||
        ship.remainingWeight < e.value.weight) {
      throw const EndlessSnapshotException('checkpointReservationCapacity');
    }
    if (ship.balance != null) s.futureMoves.projectedBalance(ship);
  }
  if (s.configuration.arenaProfile != null) {
    _validateGeometry(
      s.transfer.yard,
      r.placements.where(
        (p) => s.transfer.yard.sourceOf(p.cargoId)?.cargo != null,
      ),
      s.configuration.arenaProfile!,
    );
  }
}
