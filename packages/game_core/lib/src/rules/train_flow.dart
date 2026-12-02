import '../entities/entity_id.dart';
import '../entities/train.dart';
import '../entities/train_yard.dart';
import 'cargo_accessibility.dart';

final class TrainFlowResult {
  TrainFlowResult._({
    required this.yard,
    this.issue,
    Iterable<EntityId> departed = const [],
    Iterable<EntityId> activated = const [],
  }) : departedWagonIds = List.unmodifiable(departed),
       activatedWagonIds = List.unmodifiable(activated);
  final TrainYard yard;
  final TrainOperationIssue? issue;
  final List<EntityId> departedWagonIds;
  final List<EntityId> activatedWagonIds;
  bool get changed =>
      departedWagonIds.isNotEmpty || activatedWagonIds.isNotEmpty;
}

/// One explicit logical flow step for one train. No clocks or new wagon data.
final class TrainFlow {
  const TrainFlow();
  TrainFlowResult advance(TrainYard yard, EntityId trainId) {
    final train = yard.trainById(trainId);
    if (train == null)
      return TrainFlowResult._(
        yard: yard,
        issue: TrainOperationIssue.trainNotFound,
      );
    final departed = <EntityId>[];
    final activated = <EntityId>[];
    final wagons = train.wagons.map((w) {
      if (w.status == WagonStatus.active && w.isEmpty) {
        departed.add(w.id);
        return w.withStatus(WagonStatus.departed);
      }
      return w;
    }).toList();
    if (train.flowPolicy.isSequential) {
      var slots =
          train.flowPolicy.activeWagonLimit! -
          wagons.where((w) => w.status == WagonStatus.active).length;
      for (var i = 0; i < wagons.length && slots > 0; i++) {
        if (wagons[i].status == WagonStatus.notArrived) {
          activated.add(wagons[i].id);
          wagons[i] = wagons[i].withStatus(WagonStatus.active);
          slots--;
        }
      }
    }
    if (departed.isEmpty && activated.isEmpty)
      return TrainFlowResult._(yard: yard);
    final next = Train(
      id: train.id,
      wagons: wagons,
      flowPolicy: train.flowPolicy,
    );
    return TrainFlowResult._(
      yard: yard.replacing(next),
      departed: departed,
      activated: activated,
    );
  }
}
