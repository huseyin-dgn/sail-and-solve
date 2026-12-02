import 'cargo_transfer_state.dart';
import 'entity_id.dart';
import 'future_move.dart';
import 'model_validation.dart';

final class LinkedCargoRules {
  const LinkedCargoRules({required this.colorId, required this.categoryId});
  final EntityId colorId, categoryId;
}

final class LinkedCargoCost {
  const LinkedCargoCost({required this.consumeMove, required this.advanceTurn});
  final bool consumeMove, advanceTurn;
}

/// Stable references only. Current ownership and status are derived from the
/// authoritative transfer state and the shared Future Move ledger.
final class LinkedCargoGroup {
  LinkedCargoGroup({
    required this.id,
    required Iterable<EntityId> memberIds,
    required this.initialWagonId,
    required this.rules,
    this.delayTurns,
  }) : memberIds = List.unmodifiable(
         immutableUniqueById(memberIds, (id) => id, 'group members').toList()
           ..sort((a, b) => a.value.compareTo(b.value)),
       ) {
    if (this.memberIds.length < 2 ||
        this.memberIds.length > 3 ||
        (delayTurns != null && delayTurns! <= 0))
      throw ArgumentError('Invalid linked group');
  }
  final EntityId id, initialWagonId;
  final List<EntityId> memberIds;
  final LinkedCargoRules rules;
  final int? delayTurns;
}

final class LinkedCargoConfiguration {
  LinkedCargoConfiguration({
    required this.enabled,
    required Iterable<LinkedCargoGroup> groups,
    this.cost,
  }) : groups = List.unmodifiable(
         immutableUniqueById(groups, (g) => g.id, 'linked groups').toList()
           ..sort((a, b) => a.id.value.compareTo(b.id.value)),
       ) {
    if (!enabled && this.groups.isNotEmpty)
      throw ArgumentError('Disabled linked groups');
    final members = <EntityId>{};
    for (final group in this.groups) {
      for (final member in group.memberIds) {
        if (!members.add(member))
          throw ArgumentError('Conflicting linked membership');
      }
    }
  }
  final bool enabled;
  final List<LinkedCargoGroup> groups;
  final LinkedCargoCost? cost;
  LinkedCargoGroup? group(EntityId id) =>
      enabled ? groups.where((g) => g.id == id).firstOrNull : null;
  LinkedCargoGroup? groupFor(EntityId cargoId) => enabled
      ? groups.where((g) => g.memberIds.contains(cargoId)).firstOrNull
      : null;
  int delayFor(LinkedCargoGroup group, FutureMoveConfiguration? future) =>
      group.delayTurns ?? future?.delayFor(group.memberIds.first) ?? 0;
  void validate(CargoTransferState state, FutureMoveConfiguration? future) {
    for (final group in groups) {
      for (final member in group.memberIds) {
        final source = state.locate(member);
        if (source == null ||
            (source.kind != CargoLocationKind.activeWagon &&
                source.kind != CargoLocationKind.notArrivedWagon) ||
            source.address.ownerId != group.initialWagonId ||
            source.cargo.properties.colorId != group.rules.colorId ||
            source.cargo.properties.categoryId != group.rules.categoryId) {
          throw ArgumentError('Invalid linked source/color/category');
        }
      }
      final delays = group.memberIds
          .map((id) => future?.delayFor(id) ?? 0)
          .toSet();
      if ((group.delayTurns == null && delays.length > 1) ||
          (group.delayTurns != null && future?.enabled != true))
        throw ArgumentError('Linked delay policy required');
      if (delayFor(group, future) > 0 &&
          (cost == null || !cost!.consumeMove || !cost!.advanceTurn)) {
        throw ArgumentError(
          'Delayed groups must preserve the GC-10 move/turn contract',
        );
      }
    }
  }
}

enum LinkedCargoStatus {
  available,
  blocked,
  pending,
  loaded,
  shipped,
  unavailable,
}
