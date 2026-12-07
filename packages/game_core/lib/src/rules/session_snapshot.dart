part of 'game_engine.dart';

final class EndlessSnapshotException implements Exception {
  const EndlessSnapshotException(this.code);
  final String code;
  @override
  String toString() => 'EndlessSnapshotException($code)';
}

/// Versioned event-sourced snapshot plus complete materialized canonical state.
/// Replay uses real commands and compares every saved domain projection. No
/// public GameState hydration, fake ownership, or widget serialization exists.
final class EndlessJournal {
  EndlessJournal({
    required this.initialConfiguration,
    required EntityId sessionId,
  }) : _state = GameState.initial(
         sessionId: sessionId,
         configuration: initialConfiguration,
       ),
       _origin = sessionId {
    if (initialConfiguration.endless == null)
      throw ArgumentError('Endless policy required');
    execute(StartGame(sessionId: sessionId, expectedVersion: 0));
  }
  EndlessJournal._(
    this.initialConfiguration,
    this._state,
    this._origin,
    this._entries,
  );
  final GameConfiguration initialConfiguration;
  final EntityId _origin;
  GameState _state;
  GameState get state => _state;
  String get runId => _origin.value;
  Object? _transaction;
  bool get transactionPending => _transaction != null;
  Object beginTransaction() {
    if (_transaction != null) throw StateError('Journal transaction pending');
    return _transaction = Object();
  }

  void endTransaction(Object token) {
    if (!identical(token, _transaction))
      throw StateError('Wrong transaction token');
    _transaction = null;
  }

  EndlessJournal fork() {
    final copy = EndlessJournal._(initialConfiguration, _state, _origin, [
      ..._entries,
    ]);
    copy._checkpoint = _checkpoint;
    copy.compactionCount = compactionCount;
    return copy;
  }

  void adopt(EndlessJournal staged, GameState expected, {Object? transaction}) {
    if ((_transaction != null && !identical(transaction, _transaction)) ||
        !identical(_state, expected) ||
        staged._origin != _origin ||
        !identical(staged.initialConfiguration, initialConfiguration)) {
      throw StateError('Stale staged journal');
    }
    _state = staged._state;
    _entries = staged._entries;
    _checkpoint = staged._checkpoint;
    compactionCount = staged.compactionCount;
    lastCompactionError = staged.lastCompactionError;
  }

  List<Map<String, Object?>> _entries = [];
  Map<String, Object?>? _checkpoint;
  int compactionCount = 0;
  Object? lastCompactionError;
  int get entryCount => _entries.length;
  bool get atPersistenceBudget =>
      entryCount >= initialConfiguration.endless!.maxJournalEntries;
  GameCommandResult execute(
    GameCommand command, {
    int? activeElapsedMilliseconds,
  }) {
    if (transactionPending)
      return GameCommandResult._(
        _state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.transactionPending,
      );
    if (atPersistenceBudget)
      return GameCommandResult._(
        _state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.persistenceBudgetReached,
      );
    final encoded = Map<String, Object?>.from(
      jsonDecode(jsonEncode(_encodeCommand(command))) as Map,
    );
    final before = _state;
    final result = const GameEngine().execute(
      before,
      command,
      activeElapsedMilliseconds: activeElapsedMilliseconds,
    );
    if (!identical(result.state, before)) {
      _state = result.state;
      _entries.add({
        'command': encoded,
        'elapsed': activeElapsedMilliseconds,
        'status': result.status.name,
        'issue': result.issue?.name,
      });
    }
    final threshold = initialConfiguration.endless!.checkpointEvery;
    if (threshold != null && entryCount >= threshold) {
      try {
        compact();
        return GameCommandResult._(
          _state,
          result.status,
          issue: result.issue,
          transformationIssue: result.transformationIssue,
          transformation: result.transformation,
          transfer: result.transfer,
          transfers: result.transfers,
          checkpoint: null,
          events: [
            ...result.events,
            const GameEvent(GameEventKind.undoBarrier),
          ],
        );
      } catch (error) {
        lastCompactionError = error;
      }
    }
    return result;
  }

  /// Build, serialize and independently hydrate before swapping either state or
  /// journal. The save layer still performs its existing atomic queued write.
  /// This explicit compaction boundary closes unsafe rewind history, preserving
  /// every spent allowance and all live domain facts.
  int compact({bool Function(Map<String, Object?> candidate)? commitCheck}) {
    if (transactionPending)
      throw const EndlessSnapshotException('transactionPending');
    final before = _state;
    final archived = _archiveSettledWaves(before);
    final candidate = _runtimeCopy(
      archived,
      barrier: true,
      runtime: archived.runtime.copy(hint: null),
      outcome: before.outcome,
    );
    final data = Map<String, Object?>.from(
      jsonDecode(jsonEncode(_checkpointData(candidate))) as Map,
    );
    final restored = _readCheckpoint(data, initialConfiguration);
    if (jsonEncode(canonicalGameState(restored)) !=
            jsonEncode(canonicalGameState(candidate)) ||
        commitCheck?.call(data) == false)
      throw const EndlessSnapshotException('compactionRejected');
    _state = candidate;
    _checkpoint = data;
    _entries = [];
    compactionCount++;
    lastCompactionError = null;
    return jsonEncode(data).length;
  }

  Map<String, Object?> snapshot(String owner) {
    if (owner.isEmpty) throw ArgumentError('Owner required');
    final p = initialConfiguration.endless!;
    return Map.unmodifiable(
      jsonDecode(
        jsonEncode({
          'schema': _checkpoint == null ? 1 : 2,
          'owner': owner,
          'configuration': p.id,
          'version': p.version,
          'seed': p.seed,
          'provider': p.provider.id,
          'providerVersion': p.provider.version,
          'origin': _origin.value,
          'history': p.historyPolicy.name,
          if (_checkpoint != null) 'archivePolicy': p.archivePolicy.name,
          'commands': _entries,
          if (_checkpoint != null) 'checkpoint': _checkpoint,
          if (_checkpoint != null) 'compactions': compactionCount,
          'canonical': canonicalGameState(_state),
        }),
      ) as Map<String, Object?>,
    );
  }

  static EndlessJournal restore(
    Object? value, {
    required GameConfiguration configuration,
    required String owner,
    required EntityId resumedSessionId,
  }) {
    try {
      final p = configuration.endless;
      if (p == null ||
          value is! Map ||
          (value['schema'] != 1 && value['schema'] != 2))
        throw const EndlessSnapshotException('unsupportedSchema');
      if (value['owner'] != owner ||
          value['configuration'] != p.id ||
          value['version'] != p.version ||
          value['seed'] != p.seed ||
          value['provider'] != p.provider.id ||
          value['providerVersion'] != p.provider.version ||
          value['history'] != p.historyPolicy.name)
        throw const EndlessSnapshotException('ownerOrContentMismatch');
      if (value['schema'] == 2 &&
          value['archivePolicy'] != p.archivePolicy.name) {
        throw const EndlessSnapshotException('archivePolicyMismatch');
      }
      final origin = EntityId(value['origin'] as String);
      if (resumedSessionId == origin)
        throw const EndlessSnapshotException('resumeIdentityMustChange');
      final entries = (value['commands'] as List)
          .map((e) => Map<String, Object?>.from(e as Map))
          .toList();
      if ((entries.isEmpty && value['schema'] == 1) ||
          entries.length > p.maxJournalEntries ||
          (entries.length == p.maxJournalEntries && p.checkpointEvery == null))
        throw const EndlessSnapshotException('journalBudget');
      var s = value['schema'] == 2
          ? _readCheckpoint(value['checkpoint'], configuration)
          : GameState.initial(sessionId: origin, configuration: configuration);
      for (final entry in entries) {
        if (entry.containsKey('resume')) {
          s = _resumeBoundary(s, EntityId(entry['resume'] as String));
          continue;
        }
        final command = _decodeCommand(
          Map<String, Object?>.from(entry['command'] as Map),
          s,
        );
        final r = const GameEngine().execute(
          s,
          command,
          activeElapsedMilliseconds: entry['elapsed'] as int?,
        );
        if (r.status.name != entry['status'] ||
            r.issue?.name != entry['issue'] ||
            identical(r.state, s)) {
          throw const EndlessSnapshotException('invalidCommandHistory');
        }
        s = r.state;
      }
      if (jsonEncode(canonicalGameState(s)) != jsonEncode(value['canonical'])) {
        throw const EndlessSnapshotException('canonicalMismatch');
      }
      if (s.sessionId == resumedSessionId)
        throw const EndlessSnapshotException('resumeIdentityMustChange');
      s = _resumeBoundary(s, resumedSessionId);
      final journal = EndlessJournal._(configuration, s, origin, [
        ...entries,
        {'resume': resumedSessionId.value},
      ]);
      if (value['schema'] == 2) {
        journal._checkpoint = Map<String, Object?>.from(
          value['checkpoint'] as Map,
        );
        journal.compactionCount = value['compactions'] as int;
        if (journal.compactionCount <= 0)
          throw const EndlessSnapshotException('compactionCount');
      }
      if (p.checkpointEvery != null &&
          journal.entryCount >= p.checkpointEvery!) {
        journal.compact();
      }
      return journal;
    } on EndlessSnapshotException {
      rethrow;
    } catch (_) {
      throw const EndlessSnapshotException('corruptSnapshot');
    }
  }
}

GameState _resumeBoundary(GameState s, EntityId id) => _runtimeCopy(
  s,
  sessionId: id,
  runtime: s.runtime.copy(hint: null),
  version: s.version + 1,
  barrier: true,
  status: s.isTerminal ? s.status : GameSessionStatus.paused,
  outcome: s.isTerminal && s.outcome != null
      ? _rekeyOutcome(s.outcome!, id)
      : null,
);

Map<String, Object?> _address(CargoAddress a) => {
  'kind': a.kind.name,
  'owner': a.ownerId.value,
};

/// Portable command interchange for offline certificates and CLI replay. These
/// are proposals only; callers must still execute through GameEngine guards.
GameCommand decodeGameCommand(Map<String, Object?> value, GameState state) =>
    _decodeCommand(value, state);
Map<String, Object?> encodeGameCommand(GameCommand command) =>
    Map.unmodifiable(_encodeCommand(command));
Map<String, Object?> _destinationJson(CargoDestination a) => {
  'kind': a.kind.name,
  'owner': a.ownerId?.value,
  'area': a.targetAreaId?.value,
  'ship': a.directShipId?.value,
};
CargoAddress _readAddress(Map value) => CargoAddress(
  CargoLocationKind.values.byName(value['kind'] as String),
  EntityId(value['owner'] as String),
);
CargoDestination _readDestination(Map value) {
  EntityId? id(String key) =>
      value[key] == null ? null : EntityId(value[key] as String);
  return switch (CargoDestinationKind.values.byName(value['kind'] as String)) {
    CargoDestinationKind.ship => CargoDestination.ship(id('owner')),
    CargoDestinationKind.storage => CargoDestination.storage(id('owner')!),
    CargoDestinationKind.wagon => CargoDestination.wagon(id('owner')!),
    CargoDestinationKind.transformation => CargoDestination.transformation(
      id('owner')!,
    ),
    CargoDestinationKind.areaTransfer => CargoDestination.areaTransfer(
      pointId: id('owner')!,
      targetAreaId: id('area')!,
      directShipId: id('ship'),
    ),
  };
}

Map<String, Object?> _encodeCommand(GameCommand c) => {
  'session': c.sessionId.value,
  'version': c.expectedVersion,
  ...switch (c) {
    StartGame() => {'kind': 'start'},
    PauseGame() => {'kind': 'pause'},
    ResumeGame() => {'kind': 'resume'},
    AdvanceGameTime() => {'kind': 'clock', 'time': c.activeMilliseconds},
    UndoCommand() => {'kind': 'undo'},
    CreateCheckpoint() => {'kind': 'checkpoint'},
    RestoreCheckpoint() => {
      'kind': 'restore',
      'checkpointVersion': c.checkpoint.snapshot.version,
    },
    WaitFutureMove() => {'kind': 'wait', 'next': c.untilNext},
    CancelFutureMove() => {'kind': 'cancel', 'operation': c.operationId.value},
    RetryEndlessContent() => {'kind': 'retry'},
    EndEndlessRun() => {'kind': 'end'},
    UseAssistance() => {
      'kind': 'assist',
      'type': c.kind.name,
      if (c.purchased) 'purchased': true,
      'owner': c.ownerId?.value,
      'area': c.areaId?.value,
      if (c.solutionProof != null) 'proof': c.solutionProof,
    },
    TransferCargo() => {
      'kind': 'transfer',
      'cargo': c.transfer.cargoId.value,
      'source': _address(c.transfer.source),
      'target': _destinationJson(c.transfer.destination),
      'confirm': c.transfer.confirmStorage,
      'area': c.transfer.areaId?.value,
      if (c.transfer.balanceRegion != null)
        'balanceRegion': c.transfer.balanceRegion!.name,
    },
    TransferCargoGroup() => {
      'kind': 'group',
      'group': c.transfer.groupId.value,
      'area': c.transfer.areaId?.value,
      'sources': {
        for (final e in c.transfer.sources.entries)
          e.key.value: _address(e.value),
      },
      'assignments': {
        for (final e in c.transfer.assignments.entries)
          e.key.value: e.value.value,
      },
      if (c.transfer.balanceRegions.isNotEmpty)
        'balanceRegions': {
          for (final e in c.transfer.balanceRegions.entries)
            e.key.value: e.value.name,
        },
    },
    TransformCargo() => {
      'kind': 'transform',
      'station': c.stationId.value,
      'recipe': c.recipeId.value,
      'area': c.areaId?.value,
      'sources': {
        for (final e in c.sources.entries) e.key.value: _address(e.value),
      },
    },
  },
};
GameCommand _decodeCommand(Map<String, Object?> c, GameState s) {
  final session = EntityId(c['session'] as String),
      version = c['version'] as int?;
  EntityId? id(String key) =>
      c[key] == null ? null : EntityId(c[key] as String);
  Map<EntityId, CargoAddress> sources() => {
    for (final e in (c['sources'] as Map).entries)
      EntityId(e.key as String): _readAddress(e.value as Map),
  };
  return switch (c['kind']) {
    'start' => StartGame(sessionId: session, expectedVersion: version),
    'pause' => PauseGame(sessionId: session, expectedVersion: version),
    'resume' => ResumeGame(sessionId: session, expectedVersion: version),
    'clock' => AdvanceGameTime(
      sessionId: session,
      expectedVersion: version!,
      activeMilliseconds: c['time'] as int,
    ),
    'undo' => UndoCommand(sessionId: session, expectedVersion: version!),
    'checkpoint' => CreateCheckpoint(
      sessionId: session,
      expectedVersion: version!,
    ),
    'restore' when s.checkpoint?.snapshot.version == c['checkpointVersion'] =>
      RestoreCheckpoint(
        sessionId: session,
        expectedVersion: version!,
        checkpoint: s.checkpoint!,
      ),
    'wait' => WaitFutureMove(
      sessionId: session,
      expectedVersion: version!,
      untilNext: c['next'] as bool,
    ),
    'cancel' => CancelFutureMove(
      sessionId: session,
      expectedVersion: version!,
      operationId: id('operation')!,
    ),
    'retry' => RetryEndlessContent(
      sessionId: session,
      expectedVersion: version!,
    ),
    'end' => EndEndlessRun(sessionId: session, expectedVersion: version!),
    'assist' => UseAssistance(
      sessionId: session,
      expectedVersion: version!,
      kind: AssistanceKind.values.byName(c['type'] as String),
      purchased: c['purchased'] == true,
      solutionProof: c['proof'] == null
          ? null
          : Map<String, Object?>.from(c['proof'] as Map),
      ownerId: id('owner'),
      areaId: id('area'),
    ),
    'transfer' => TransferCargo(
      sessionId: session,
      expectedVersion: version,
      transfer: CargoTransferCommand(
        cargoId: id('cargo')!,
        source: _readAddress(c['source'] as Map),
        destination: _readDestination(c['target'] as Map),
        confirmStorage: c['confirm'] as bool,
        areaId: id('area'),
        balanceRegion: c['balanceRegion'] == null
            ? null
            : CargoRegion.values.byName(c['balanceRegion'] as String),
      ),
    ),
    'group' => TransferCargoGroup(
      sessionId: session,
      expectedVersion: version!,
      transfer: LinkedCargoTransferCommand(
        groupId: id('group')!,
        sources: sources(),
        areaId: id('area'),
        assignments: {
          for (final e in (c['assignments'] as Map).entries)
            EntityId(e.key as String): EntityId(e.value as String),
        },
        balanceRegions: {
          for (final e in ((c['balanceRegions'] ?? const {}) as Map).entries)
            EntityId(e.key as String): CargoRegion.values.byName(
              e.value as String,
            ),
        },
      ),
    ),
    'transform' => TransformCargo(
      sessionId: session,
      expectedVersion: version!,
      stationId: id('station')!,
      recipeId: id('recipe')!,
      areaId: id('area'),
      sources: sources(),
    ),
    _ => throw const EndlessSnapshotException('unsupportedCommand'),
  };
}

/// All domain facts are materialized for audit, corruption checking and migration.
/// No hidden matching details from this persistence model are sent to hint UI.
Map<String, Object?> canonicalGameState(GameState s) {
  Map<String, Object?> cargo(CargoContainer c) => {
    'id': c.id.value,
    'size': c.size.id.value,
    'units': c.capacityUnits,
    'weight': c.weight,
    'source': c.sourceWagonId?.value,
    'color': c.properties.colorId?.value,
    'category': c.properties.categoryId?.value,
    'word': c.properties.wordId?.value,
    'features': c.properties.featureIds.map((id) => id.value).toList(),
  };
  Map<String, Object?> ship(Ship sh) => {
    'id': sh.id.value,
    'capacity': sh.totalCapacity,
    'weight': sh.capacity.maxWeight,
    'target': sh.capacity.targetUnits,
    'accepts': sh.acceptanceConditionIds.map((id) => id.value).toList(),
    'combination': sh.acceptanceCombination?.name,
    'departure': sh.departureConditionIds.map((id) => id.value).toList(),
    'cargo': sh.loadedCargo.map(cargo).toList(),
    'balance': sh.balance == null
        ? null
        : {
            'order': sh.balance!.configuration.loadingOrder
                .map((r) => r.name)
                .toList(),
            'frontRear': sh.balance!.configuration.frontRearTolerance,
            'leftRight': sh.balance!.configuration.leftRightTolerance,
            if (sh.balance!.configuration.manualPlacement) 'manual': true,
            if (s.transfer.yard.physicalIndex != null &&
                sh.balance!.configuration.vacancyPolicy != null)
              'vacancy': sh.balance!.configuration.vacancyPolicy!.name,
            'next': sh.balance!.nextSequence,
            'assignments': {
              for (final e in sh.balance!.assignments.entries)
                e.key.value: e.value.name,
            },
            'sequences': {
              for (final e in sh.balance!.loadingSequences.entries)
                e.key.value: e.value,
            },
          },
  };
  final t = s.transfer, r = s.runtime, lineage = t.transformation?.lineage;
  return {
    'configuration': s.configuration.id.value,
    'matching': {
      for (final e in s.configuration.matching.catalog.conditions.entries)
        e.key.value: _conditionData(e.value),
    },
    'recipes': [
      for (final r
          in s.configuration.transformation?.recipes ??
              <TransformationRecipe>[])
        _recipeData(r),
    ],
    'requiresVersion': s._requiresTransferVersion,
    'session': s.sessionId.value,
    'status': s.status.name,
    'version': s.version,
    'turn': s.turn,
    'moves': s.movesUsed,
    'elapsed': s.activeElapsedMilliseconds,
    'undo': s.undoRemaining,
    'historyLength': s.historyLength,
    'barrier': s.undoBarrierVersion,
    'checkpoint': s.checkpoint?.snapshot.version,
    'restores': s.checkpointRestoresUsed,
    'trains': [
      for (final train in t.yard.trains)
        {
          'id': train.id.value,
          'limit': train.flowPolicy.activeWagonLimit,
          'wagons': [
            for (final w in train.wagons)
              {
                'id': w.id.value,
                'status': w.status.name,
                'cargo': w.cargo.map(cargo).toList(),
                'removed': w.removedCargoIds.map((id) => id.value).toList(),
                'access': [
                  for (final a in w.access)
                    {
                      'id': a.cargoId.value,
                      'visible': a.isVisible,
                      'blockers': a.blockedBy.map((id) => id.value).toList(),
                      'layer': a.layer,
                      'column': a.position?.column,
                      'row': a.position?.row,
                    },
                ],
              },
          ],
        },
    ],
    'blockers': [
      for (final e in t.yard.blockers) [e.cargoId.value, e.blockerId.value],
    ],
    if (t.yard.physicalIndex != null)
      'physicalLayout': t.yard.physicalLayoutData,
    'profile': s.configuration.arenaProfile == null
        ? null
        : {
            'width': s.configuration.arenaProfile!.size.width,
            'length': s.configuration.arenaProfile!.size.height,
            'layers': s.configuration.arenaProfile!.layerLimit,
            'difficulty': s.configuration.arenaProfile!.difficultyKey,
            'narrow': s.configuration.arenaProfile!.narrow,
            'covered': s.configuration.arenaProfile!.allowFullyCoveredCargo,
            'regions': [
              for (final a in s.configuration.arenaProfile!.usableRegions)
                [a.column, a.row, a.width, a.length],
            ],
          },
    'placements':
        (r.placements.isEmpty && r.archive.isEmpty
                ? s.configuration.endless?.initialPlacements ??
                      <EndlessPlacement>[]
                : r.placements)
            .map((p) => p.toJson())
            .toList(),
    'docks': [
      for (final d in t.fleet.loadingPoints)
        {'id': d.id.value, 'ship': d.ship == null ? null : ship(d.ship!)},
    ],
    'queue': t.fleet.queue.ships.map(ship).toList(),
    'departed': t.fleet.departedShips.map(ship).toList(),
    'stores': [
      for (final st in t.storages)
        {
          'id': st.id.value,
          'capacity': st.capacity,
          'cargo': st.cargo.map(cargo).toList(),
        },
    ],
    'retrieval': t.remainingRetrievals,
    'areas': [
      for (final a in t.consequence?.configuration.areas ?? <CargoArea>[])
        {
          'id': a.id.value,
          'trains': a.trainIds.map((id) => id.value).toList(),
          'docks': a.loadingPointIds.map((id) => id.value).toList(),
          'store': a.storageId.value,
        },
    ],
    'points': [
      for (final a
          in t.consequence?.configuration.transferPoints ??
              <AreaTransferPoint>[])
        {
          'id': a.id.value,
          'from': a.fromAreaId.value,
          'to': a.toAreaId.value,
          'direction': a.direction.name,
          'policy': a.policy.name,
        },
    ],
    'held': [
      for (final e in t.consequence?.cargo ?? <TransferPointCargo>[])
        {
          'cargo': cargo(e.cargo),
          'point': e.pointId.value,
          'area': e.areaId.value,
        },
    ],
    'future': {
      'next': s.futureMoves.nextSequence,
      'cancellations': s.futureMoves.cancellationsRemaining,
      'operations': [
        for (final op in s.futureMoves.operations)
          {
            'id': op.id.value,
            'group': op.groupId?.value,
            'sequence': op.sequence,
            'issued': op.issuedTurn,
            'completion': op.completionTurn,
            'status': op.status.name,
            'members': [
              for (final m in op.members)
                {
                  'cargo': m.cargoId.value,
                  'source': _address(m.source),
                  'ship': m.shipId.value,
                  'point': m.pointId.value,
                  'area': m.areaId?.value,
                  'capacity': m.reservedCapacity,
                  'weight': m.reservedWeight,
                  'position': m.balanceReservation?.sequence,
                  'region': m.balanceReservation?.region.name,
                },
            ],
          },
      ],
    },
    'groups': [
      for (final g
          in s.configuration.linkedCargo?.groups ?? <LinkedCargoGroup>[])
        {
          'id': g.id.value,
          'members': g.memberIds.map((id) => id.value).toList(),
          'wagon': g.initialWagonId.value,
          'delay': g.delayTurns,
          'color': g.rules.colorId.value,
          'category': g.rules.categoryId.value,
        },
    ],
    'transformation': lineage == null
        ? null
        : {
            'roots': lineage.initialIds.map((id) => id.value).toList(),
            if (lineage.archivedRecords != 0)
              'archivedRecords': lineage.archivedRecords,
            'live': lineage.liveIds.map((id) => id.value).toList(),
            'consumed': lineage.consumedIds.map((id) => id.value).toList(),
            'all': lineage.cargoById.values.map(cargo).toList(),
            'ancestors': {
              for (final e in lineage.rootsById.entries)
                e.key.value: e.value.map((id) => id.value).toList(),
            },
            'records': [
              for (final a in lineage.records)
                {
                  'id': a.id.value,
                  'recipe': a.recipeId.value,
                  'recipeVersion': a.recipeVersion,
                  'sequence': a.sequence,
                  'version': a.stateVersion,
                  'station': a.stationId.value,
                  'area': a.areaId?.value,
                  'cost': a.rightCost,
                  'inputs': a.inputIds.map((id) => id.value).toList(),
                  'outputs': a.outputs.map(cargo).toList(),
                  'sources': a.sourceAddresses.map(_address).toList(),
                  'retired': a.retiredGroupIds.map((id) => id.value).toList(),
                },
            ],
            'rights': {
              for (final e in t.transformation!.remainingRights.entries)
                e.key.value: e.value,
            },
            'outputs': [
              for (final o in t.transformation!.outputs)
                {
                  'cargo': cargo(o.cargo),
                  'station': o.stationId.value,
                  'area': o.areaId?.value,
                },
            ],
          },
    'assistance': {
      'used': {for (final e in r.used.entries) e.key.name: e.value},
      if (r.paidHints > 0) 'paidHints': r.paidHints,
      'moves': r.extraMoves,
      'milliseconds': r.extraMilliseconds,
      'undos': r.undoUsed,
      'checkpoints': r.checkpointsUsed,
      'mechanics': r.mechanics,
    },
    'endless': {
      'sequence': r.sequence,
      'stage': r.stage,
      'issue': r.endlessIssue?.name,
      'ended': r.ended,
      'waveRoots': [
        for (final roots in r.waveRoots) roots.map((id) => id.value).toList(),
      ],
      'shipped': _totalShipped(s),
      'completedGoals': _totalCompleted(s),
      if (!r.archive.isEmpty) 'archive': r.archive.toJson(),
    },
  };
}

GameOutcome _rekeyOutcome(GameOutcome o, EntityId id) => GameOutcome(
  mode: o.mode,
  sessionId: id,
  configurationId: o.configurationId,
  kind: o.kind,
  reason: o.reason,
  initialCargoCount: o.initialCargoCount,
  shippedCargoCount: o.shippedCargoCount,
  remainingCargoCount: o.remainingCargoCount,
  activeShipCargoCount: o.activeShipCargoCount,
  departedShipCount: o.departedShipCount,
  movesUsed: o.movesUsed,
  turn: o.turn,
  legalMoves: o.legalMoves,
  recovery: o.recovery,
  physicalCargoCount: o.physicalCargoCount,
  completedGoalCount: o.completedGoalCount,
);
