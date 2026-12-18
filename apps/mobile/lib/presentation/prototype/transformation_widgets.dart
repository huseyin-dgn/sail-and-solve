// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import 'dense_arena_canvas.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_game_art.dart';
import 'prototype_l10n.dart';
import 'quayside_cargo_art.dart';

String transformationExplanation(
  PrototypeL10n p,
  TransformationOptions options, {
  bool reachable = true,
}) {
  String text(String tr, String en) => p.tr ? tr : en;
  final issues = options.issues;
  if (issues.contains(TransformationIssue.integrity) ||
      issues.contains(TransformationIssue.commitRejected))
    return text(
      'Dönüşüm teknik olarak doğrulanamadı. İşlem uygulanmadı.',
      'The transformation could not be verified. No operation was applied.',
    );
  if (issues.contains(TransformationIssue.stationNotFound) ||
      issues.contains(TransformationIssue.disabled))
    return text(
      'Dönüşüm istasyonu şu anda kullanılamıyor.',
      'The transformation station is currently unavailable.',
    );
  if (issues.contains(TransformationIssue.recipeNotFound))
    return text(
      'Bu istasyonda uygun tarif bulunmuyor.',
      'No suitable recipe is available at this station.',
    );
  if (issues.contains(TransformationIssue.sourceChanged)) return p.t('stale');
  if (!reachable || issues.contains(TransformationIssue.areaAccessDenied))
    return text(
      'Dönüşüm istasyonu bu alandan erişilebilir değil.',
      'The station is not accessible from this area.',
    );
  if (options.isIncomplete)
    return text(
      'Dönüşüm seçenekleri kesin olarak değerlendirilemedi.',
      'Transformation options could not be fully evaluated.',
    );
  if (issues.contains(TransformationIssue.insufficientRights))
    return text(
      'Tarif için dönüşüm hakkı yetersiz.',
      'Not enough transformation rights for this recipe.',
    );
  if (issues.contains(TransformationIssue.moveLimit))
    return text(
      'Bu tarif için hamle hakkı kalmadı.',
      'No moves remain for this recipe.',
    );
  if (issues.contains(TransformationIssue.outputFull))
    return text(
      'Çıktı alanında yeterli yer yok. Önce çıktıları taşı.',
      'The output bay is full. Move its cargo first.',
    );
  if (issues.contains(TransformationIssue.capacity))
    return text(
      'Girdiler tarifin veya istasyonun kapasitesini aşıyor.',
      'The inputs exceed the recipe or station capacity.',
    );
  if (issues.contains(TransformationIssue.sourceUnsupported))
    return text(
      'Tarif bu yükün bulunduğu konumu kabul etmiyor.',
      'The recipe does not accept this cargo location.',
    );
  if (issues.contains(TransformationIssue.locked))
    return text(
      'Gerekli yük başka bir işlem için ayrılmış.',
      'A required load is reserved by another operation.',
    );
  if (issues.contains(TransformationIssue.blocked))
    return text(
      'Önce engelleyen yükü kaldır.',
      'Remove the blocking cargo first.',
    );
  if (issues.contains(TransformationIssue.partialGroup))
    return text(
      'Bağlı yük grubunun tamamını seç.',
      'Select the complete linked cargo group.',
    );
  return text(
    'Bu tarif için uygun girdiler eksik.',
    'Matching inputs for this recipe are missing.',
  );
}

/// The modal always explains an unavailable recipe. Opening it never executes
/// a command. A stale initial selection cannot filter out other legal recipes.
Future<TransformCargo?> showTransformationDialog(
  BuildContext context,
  HarborSession session,
  GameStationView station, {
  EntityId? initialCargo,
  Set<EntityId> initialCargoIds = const {},
}) async {
  if (!session.canInteract) return null;
  final p = PrototypeL10n(context);
  final version = session.state.version, sessionId = session.state.sessionId;
  final areaId = session.interactionAreaId;
  final options = HarborSession.queries.transformations(
    session.state,
    areaId: areaId,
    stationId: station.id,
  );
  final available = station.recipes
      .where((r) => options.choices.any((c) => c.recipeId == r.id))
      .toList();
  final initial = {...initialCargoIds, if (initialCargo != null) initialCargo};
  final initialChoice = options.choices
      .where((c) => c.sources.keys.toSet().containsAll(initial))
      .firstOrNull;
  var recipe =
      available.where((r) => r.id == initialChoice?.recipeId).firstOrNull ??
      available.firstOrNull;
  final selected = <EntityId>{if (initialChoice != null) ...initial};
  final resetSelection = initial.isNotEmpty && initialChoice == null;
  final transferToStorage = session.view.consequence.heldCargo.any(
    (entry) =>
        HarborSession.queries
            .selectCargo(session.state, entry.cargo.id, areaId: areaId)
            .decision ==
        CargoMoveDecision.storageConfirmation,
  );
  var submitted = false;
  return showDialog<TransformCargo>(
    context: context,
    builder: (context) => AnimatedBuilder(
      animation: session,
      builder: (context, _) => StatefulBuilder(
        builder: (context, setState) {
          final stale =
              session.state.sessionId != sessionId ||
              session.state.version != version ||
              session.interactionAreaId != areaId ||
              !session.canInteract;
          final choices = options.choices
              .where((c) => c.recipeId == recipe?.id)
              .toList();
          final candidates = choices.expand((c) => c.sources.keys).toSet();
          final compatible = choices
              .where((c) => c.sources.keys.toSet().containsAll(selected))
              .toList();
          final exact = recipe != null && selected.length == recipe!.inputCount
              ? compatible.firstOrNull
              : null;
          return Dialog(
            key: const ValueKey('transformation-dialog'),
            insetPadding: const EdgeInsets.all(12),
            backgroundColor: const Color(0xFFE5EDEB),
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xFF6E91AC), width: 3),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: MediaQuery.sizeOf(context).height - 48,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(19),
                      ),
                      gradient: LinearGradient(
                        colors: [Color(0xFF2D6A8A), Color(0xFF123A5B)],
                      ),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFE4BB60), width: 2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_fix_high_rounded,
                          color: Color(0xFFFFDD77),
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.t('transformConfirm'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD56A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFA7772C)),
                          ),
                          child: Text(
                            '${station.rights} ${p.t('transformRights')}',
                            style: const TextStyle(
                              color: Color(0xFF183D5B),
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (stale)
                            Text(
                              p.t('stale'),
                              key: const ValueKey('transform-unavailable'),
                              style: const TextStyle(color: Color(0xFF9C2D42)),
                            ),
                          if (!stale && available.isEmpty) ...[
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 40,
                              color: Color(0xFF416E9E),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              transformationExplanation(
                                p,
                                options,
                                reachable: station.reachable,
                              ),
                              key: const ValueKey('transform-unavailable'),
                              textAlign: TextAlign.center,
                            ),
                            if (transferToStorage)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  p.tr
                                      ? 'Geçerli hamle: Hazır aktarım yükünü seçip depoya taşı.'
                                      : 'Available move: select the ready transfer cargo and move it to storage.',
                                  key: const ValueKey(
                                    'transform-alternative-move',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF1A6684),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                          if (resetSelection && available.isNotEmpty)
                            Text(
                              p.tr
                                  ? 'Önceki seçim uygun değildi. Geçerli girdiler aşağıda.'
                                  : 'The previous selection was not compatible. Available inputs are below.',
                            ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final r in available)
                                ChoiceChip(
                                  key: ValueKey('recipe-${r.id.value}'),
                                  avatar: Icon(
                                    _transformationIcon(r.kind),
                                    size: 18,
                                  ),
                                  selectedColor: const Color(0xFFF2D589),
                                  side: const BorderSide(
                                    color: Color(0xFFB4A078),
                                  ),
                                  labelStyle: const TextStyle(
                                    color: Color(0xFF173F58),
                                    fontWeight: FontWeight.w800,
                                  ),
                                  label: Text(p.t(r.kind.name)),
                                  selected: r.id == recipe?.id,
                                  onSelected: stale
                                      ? null
                                      : (_) => setState(() {
                                          recipe = r;
                                          selected.clear();
                                        }),
                                ),
                            ],
                          ),
                          if (recipe != null && !stale) ...[
                            const SizedBox(height: 8),
                            _TransformationEquation(
                              kind: recipe!.kind,
                              inputCount: recipe!.inputCount,
                              candidates: [
                                for (final id in candidates)
                                  session.state.transfer.locate(id)!.cargo,
                              ],
                              selected: selected,
                              enabled: {
                                for (final id in candidates)
                                  if (!stale &&
                                      (selected.contains(id) ||
                                          (selected.length <
                                                  recipe!.inputCount &&
                                              compatible.any(
                                                (c) =>
                                                    c.sources.containsKey(id),
                                              ))))
                                    id,
                              },
                              onToggle: (id) => setState(() {
                                if (!selected.add(id)) selected.remove(id);
                              }),
                              outputs: [
                                for (var i = 0; i < recipe!.outputs.length; i++)
                                  CargoContainer(
                                    id: EntityId('preview-$i'),
                                    size: recipe!.outputs[i].size,
                                    properties: recipe!.outputs[i].properties,
                                  ),
                              ],
                              p: p,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              p.tr
                                  ? '${recipe!.rightCost} dönüşüm hakkı kullanılır.'
                                  : '${recipe!.rightCost} ${p.t('transformRights')}',
                              key: const ValueKey('transform-cost'),
                            ),
                            if (exact == null)
                              Text(
                                '${p.t('transformMissing')}: ${(recipe!.inputCount - selected.length).clamp(0, recipe!.inputCount)}',
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          key: const ValueKey('transform-cancel'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF287CBE),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(100, 44),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            p.t('cancel'),
                            style: const TextStyle(fontFamily: 'Roboto'),
                          ),
                        ),
                        FilledButton(
                          key: const ValueKey('transform-confirm'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF079C68),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFF93ADBA),
                            disabledForegroundColor: Colors.white,
                            minimumSize: const Size(120, 44),
                          ),
                          onPressed: exact == null || stale || submitted
                              ? null
                              : () {
                                  if (submitted ||
                                      session.state.sessionId != sessionId ||
                                      session.state.version != version ||
                                      session.interactionAreaId != areaId ||
                                      !session.canInteract)
                                    return;
                                  submitted = true;
                                  Navigator.pop(
                                    context,
                                    TransformCargo(
                                      sessionId: sessionId,
                                      expectedVersion: version,
                                      stationId: station.id,
                                      recipeId: recipe!.id,
                                      sources: exact.sources,
                                      areaId: exact.areaId,
                                    ),
                                  );
                                },
                          child: Text(
                            p.t('transformConfirm'),
                            style: const TextStyle(fontFamily: 'Roboto'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

String _cargoDescription(PrototypeL10n p, CargoContainer c) =>
    '${p.color(c.properties.colorId)} · ${c.capacityUnits} · ${p.t('weight')} ${c.weight}';

IconData _transformationIcon(TransformationKind kind) => switch (kind) {
  TransformationKind.merge => Icons.call_merge_rounded,
  TransformationKind.split => Icons.call_split_rounded,
  TransformationKind.convert => Icons.palette_rounded,
};

class _TransformationEquation extends StatelessWidget {
  const _TransformationEquation({
    required this.kind,
    required this.inputCount,
    required this.candidates,
    required this.outputs,
    required this.selected,
    required this.enabled,
    required this.onToggle,
    required this.p,
  });
  final TransformationKind kind;
  final int inputCount;
  final List<CargoContainer> candidates, outputs;
  final Set<EntityId> selected, enabled;
  final ValueChanged<EntityId> onToggle;
  final PrototypeL10n p;
  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('transformation-equation'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF31657A), Color(0xFF173F58)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF96B6C5), width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x33213F51), offset: Offset(0, 2)),
      ],
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${p.t('transformSelect')} ${selected.length}/$inputCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFFE1A0),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 8,
                children: [
                  for (final cargo in candidates)
                    _TransformationCandidate(
                      key: ValueKey('transform-input-${cargo.id.value}'),
                      cargo: cargo,
                      selected: selected.contains(cargo.id),
                      p: p,
                      onTap: enabled.contains(cargo.id)
                          ? () => onToggle(cargo.id)
                          : null,
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _transformationIcon(kind),
                size: 24,
                color: const Color(0xFFFFD466),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 32,
                color: Color(0xFFFFD466),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                p.t('transformPreview'),
                style: const TextStyle(
                  color: Color(0xFFFFE1A0),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 8,
                children: [
                  for (final cargo in outputs)
                    _TransformationLoad(cargo: cargo, p: p),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TransformationCandidate extends StatelessWidget {
  const _TransformationCandidate({
    required this.cargo,
    required this.selected,
    required this.onTap,
    required this.p,
    super.key,
  });
  final CargoContainer cargo;
  final bool selected;
  final VoidCallback? onTap;
  final PrototypeL10n p;
  @override
  Widget build(BuildContext context) => Semantics(
    checked: selected,
    enabled: onTap != null,
    label: _cargoDescription(p, cargo),
    child: Material(
      color: selected
          ? const Color(0xFFE1F6EC)
          : onTap == null
          ? const Color(0xFFF0F2F6)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 104,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected
                  ? const Color(0xFF249B79)
                  : const Color(0xFFCDDBE7),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 72,
                child: QuaysideCargoArt(
                  cargo: cargo,
                  fallbackColor: cargoColor(cargo.properties.colorId),
                  fit: BoxFit.contain,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : onTap == null
                        ? Icons.lock_outline_rounded
                        : Icons.add_circle_outline_rounded,
                    size: 16,
                    color: onTap == null
                        ? const Color(0xFF8795A5)
                        : const Color(0xFF278B78),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      p.color(cargo.properties.colorId),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TransformationLoad extends StatelessWidget {
  const _TransformationLoad({required this.cargo, required this.p});
  final CargoContainer cargo;
  final PrototypeL10n p;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: cargo.capacityUnits > 1 ? 96 : 60,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 64,
          child: QuaysideCargoArt(
            cargo: cargo,
            fit: BoxFit.contain,
            fallbackColor: cargoColor(cargo.properties.colorId),
          ),
        ),
        Text(
          _cargoDescription(p, cargo),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFFFF1D5), fontSize: 11),
        ),
      ],
    ),
  );
}

class TransformationStationPanel extends StatelessWidget {
  const TransformationStationPanel({
    required this.session,
    required this.drag,
    required this.station,
    required this.progress,
    required this.onOpen,
    required this.onDrop,
    required this.onCargo,
    this.tapAccepts = false,
    this.selectedCargoIds = const {},
    super.key,
  });
  final HarborSession session;
  final HarborDragController drag;
  final GameStationView station;
  final Animation<double> progress;
  final VoidCallback onOpen;
  final void Function(HarborDragPayload, CargoDestination) onDrop;
  final ValueChanged<EntityId> onCargo;
  final bool tapAccepts;
  final Set<EntityId> selectedCargoIds;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context),
        target = CargoDestination.transformation(station.id);
    // Reuse the drag controller's per-session/version query cache.
    final valid = drag.transformationOptions.choices.any(
      (c) => c.stationId == station.id,
    );
    final accepts = tapAccepts || drag.accepts(drag.active, target);
    final transformed = session.transition?.result.transformation;
    return Align(
      alignment: Alignment.centerLeft,
      child: DragTarget<HarborDragPayload>(
        onWillAcceptWithDetails: (d) => drag.accepts(d.data.ticket, target),
        onAcceptWithDetails: (d) => onDrop(d.data, target),
        builder: (context, candidates, rejected) => Container(
          key: ValueKey('transformation-station-${station.id.value}'),
          margin: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: valid && station.reachable
                  ? const [
                      Color(0xFFAB9AF3),
                      Color(0xFF604BC4),
                      Color(0xFF264D95),
                    ]
                  : const [Color(0xFF7C8AA6), Color(0xFF435A78)],
            ),
            border: Border.all(
              color: accepts ? harborGold : const Color(0xFFB6CBEB),
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x55213867), offset: Offset(0, 2)),
            ],
          ),
          child: Stack(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: TextButton(
                      key: const ValueKey('open-transformation'),
                      onPressed: session.canInteract ? onOpen : null,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: const Color(0xFFE0E8F2),
                        minimumSize: const Size(156, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_fix_high_rounded, size: 24),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              p.t('transformConfirm'),
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD56A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${station.rights}',
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                color: Color(0xFF183D5B),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (!valid)
                            const Padding(
                              padding: EdgeInsets.only(left: 5),
                              child: Icon(Icons.info_outline_rounded, size: 18),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (station.outputs.isNotEmpty)
                    Flexible(
                      child: SizedBox(
                        height: 46,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final output in station.outputs)
                                SizedBox(
                                  width: 66,
                                  height: 44,
                                  child: ArenaCargoToken(
                                    cargo: output.cargo,
                                    drag: drag,
                                    onTap: () => onCargo(output.cargo.id),
                                    onInvalid: () {},
                                    highlight: selectedCargoIds.contains(
                                      output.cargo.id,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (transformed != null &&
                  transformed.record.stationId == station.id)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TransformationAnimation(
                      result: transformed,
                      progress: progress,
                      before: session.transition!.before,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sprites are read from committed records; animation never creates cargo.
class TransformationAnimation extends StatelessWidget {
  const TransformationAnimation({
    required this.result,
    required this.progress,
    required this.before,
    super.key,
  });
  final TransformationResult result;
  final Animation<double> progress;
  final GameState before;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = MediaQuery.disableAnimationsOf(context)
            ? 1.0
            : progress.value;
        final inputs = [
          for (final id in result.record.inputIds)
            before.transfer.locate(id)!.cargo,
        ];
        final outputs = result.record.outputs;
        return Stack(
          children: [
            for (var i = 0; i < inputs.length; i++)
              Positioned(
                left:
                    12 +
                    (bounds.maxWidth / 2 - 24 - i * 22) * (t * 2).clamp(0, 1),
                top: 12 + i * 4,
                width: 44,
                height: 36,
                child: Opacity(
                  opacity: (1 - t * 2).clamp(0, 1),
                  child: QuaysideCargoArt(
                    cargo: inputs[i],
                    fallbackColor: cargoColor(inputs[i].properties.colorId),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            for (var i = 0; i < outputs.length; i++)
              Positioned(
                left:
                    bounds.maxWidth / 2 +
                    ((i - outputs.length / 2) * 48) * (t * 2 - 1).clamp(0, 1),
                top: 16,
                width: 44,
                height: 36,
                child: Opacity(
                  opacity: (t * 2 - 1).clamp(0, 1),
                  child: QuaysideCargoArt(
                    cargo: outputs[i],
                    fallbackColor: cargoColor(outputs[i].properties.colorId),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
