// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
import 'balance_deck.dart';
import 'prototype_l10n.dart';

/// A read-only, versioned choice. Only the caller submits a normal retrieval.
Future<EntityId?> showShipManifest(
  BuildContext context,
  HarborSession session,
  GameShipView ship,
) => showDialog<EntityId>(
  context: context,
  builder: (_) => _Manifest(session: session, ship: ship),
);

class _Manifest extends StatefulWidget {
  const _Manifest({required this.session, required this.ship});
  final HarborSession session;
  final GameShipView ship;
  @override
  State<_Manifest> createState() => _ManifestState();
}

class _ManifestState extends State<_Manifest> {
  late final version = widget.session.state.version;
  late final area = widget.session.interactionAreaId;
  EntityId? selected;
  bool confirming = false, submitted = false, repair = false;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.session,
    builder: (context, _) {
      final s = widget.session, ship = widget.ship, p = PrototypeL10n(context);
      final actionStyle = TextStyle(
        fontFamily:
            Theme.of(context).textTheme.bodyMedium?.fontFamily ?? 'Roboto',
      );
      final stale =
          !s.canInteract ||
          s.state.version != version ||
          s.interactionAreaId != area;
      final index = s.view.loadingPoints.indexWhere(
        (d) => d.ship?.id == ship.id,
      );
      final colors = ship.matching.visibleConditions
          .whereType<ColorMatch>()
          .map((c) => p.color(c.colorId))
          .join(', ');
      final choices = {
        for (final c in ship.loadedCargo)
          c.id: HarborSession.queries.selectCargo(s.state, c.id, areaId: area),
      };
      final valid =
          !stale &&
          selected != null &&
          choices[selected]?.decision == CargoMoveDecision.retrieval;
      final legal = choices.entries
          .where((e) => e.value.decision == CargoMoveDecision.retrieval)
          .map((e) => e.key)
          .toList();
      final source = s.state.transfer.fleet.shipById(ship.id);
      String reason(EntityId id) => p.issue(choices[id]?.issue);
      final contents = <Widget>[
        Text(
          '${p.t('ship')} ${String.fromCharCode(65 + index)} · $colors',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        BalanceReadout(ship: ship),
        Text(
          '${p.tr ? 'Depo' : 'Storage'}: ${s.view.storage.usedCapacity}/${s.view.storage.capacity} · ${p.tr ? 'Geri taşıma hakkı' : 'Retrieval rights'}: ${s.view.retrievalsRemaining}',
        ),
        if (ship.reservedCapacity > 0)
          Text(
            '${p.t('futureReserved')}: ${ship.reservedCapacity} · ${p.t('weight')} ${ship.reservedWeight}',
          ),
        const SizedBox(height: 8),
        if (ship.balance != null)
          BalanceDeck(
            cargo: ship.loadedCargo,
            regions: source?.balance?.assignments ?? const {},
            selectedId: selected,
            onCargo: stale
                ? null
                : (id) => setState(() {
                    selected = id;
                    confirming = false;
                  }),
          ),
        if (ship.balance == null)
          for (var i = 0; i < ship.loadedCargo.length; i++)
            ListTile(
              key: ValueKey('dense-retrieve-${ship.loadedCargo[i].id.value}'),
              selected: selected == ship.loadedCargo[i].id,
              title: Text(
                '#${i + 1} · ${p.color(ship.loadedCargo[i].properties.colorId)} · ${p.t('weight')} ${ship.loadedCargo[i].weight}',
              ),
              subtitle: Text(
                '${p.tr ? 'Yük alanı' : 'Cargo units'} ${ship.loadedCargo[i].capacityUnits}',
              ),
              onTap: stale
                  ? null
                  : () => setState(() {
                      selected = ship.loadedCargo[i].id;
                      confirming = false;
                    }),
            ),
        if (ship.loadedCargo.isEmpty) Text(p.t('shipEmpty')),
        if (stale)
          Text(p.t('stale'), key: const ValueKey('manifest-stale'))
        else if (selected != null) ...[
          const SizedBox(height: 8),
          Text(
            '#${ship.loadedCargo.indexWhere((c) => c.id == selected) + 1} · ${p.tr ? 'Seçili yük' : 'Selected load'}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (!valid)
            Text(reason(selected!), key: const ValueKey('manifest-reason')),
        ] else
          Text(
            p.tr
                ? 'Güvertedeki numaralı yüklerden birini seç.'
                : 'Select a numbered load on the deck.',
          ),
        if (repair)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              legal.isEmpty
                  ? (p.tr
                        ? 'Şu anda depoya taşınabilecek yük yok. Her yükün nedenini aşağıda görebilirsin.'
                        : 'No load can be moved to storage now. See the reason for each load below.')
                  : (p.tr
                        ? 'Seçilen yükü depoya taşı, sonra gemiye yeniden yüklerken doğru bölgeyi seç. Her işlem mevcut hakkı ve hamle maliyetini kullanır.'
                        : 'Store the selected load, then choose its region when reloading. Existing rights and move costs apply.'),
              key: const ValueKey('manifest-repair-help'),
            ),
          ),
        if (repair && legal.isEmpty)
          for (final id in choices.keys)
            Text(
              '#${ship.loadedCargo.indexWhere((c) => c.id == id) + 1}: ${reason(id)}',
            ),
        if (confirming && valid)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              p.tr
                  ? 'Bu yük depoya alınsın mı? Geri taşıma hakkı ve normal hamle maliyeti kullanılır.'
                  : 'Move this load to storage? Existing retrieval rights and Core costs apply.',
              key: const ValueKey('manifest-confirmation'),
            ),
          ),
      ];
      return Dialog(
        key: const ValueKey('ship-manifest'),
        insetPadding: const EdgeInsets.all(8),
        backgroundColor: const Color(0xFFEAF5FF),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * .9,
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    key: const ValueKey('manifest-scroll'),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: const Color(0xFF123C57),
                        fontFamily:
                            Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.fontFamily ??
                            'Roboto',
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: contents,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: submitted
                          ? null
                          : () => Navigator.pop(context),
                      child: Text(p.t('cancel'), style: actionStyle),
                    ),
                    if (ship.balance?.isBalanced == false && !confirming)
                      OutlinedButton(
                        key: const ValueKey('manifest-repair'),
                        onPressed: stale
                            ? null
                            : () => setState(() {
                                repair = true;
                                selected =
                                    legal.firstOrNull ??
                                    ship.loadedCargo.firstOrNull?.id;
                              }),
                        child: Text(
                          p.tr ? 'Dengeyi düzelt' : 'Fix balance',
                          style: actionStyle,
                        ),
                      ),
                    if (confirming)
                      TextButton(
                        key: const ValueKey('manifest-cancel-confirm'),
                        onPressed: () => setState(() => confirming = false),
                        child: Text(
                          p.tr ? 'Vazgeç' : 'Keep load',
                          style: actionStyle,
                        ),
                      ),
                    FilledButton(
                      key: ValueKey(
                        confirming ? 'manifest-confirm' : 'manifest-store',
                      ),
                      onPressed: !valid || submitted
                          ? null
                          : () {
                              if (submitted) return;
                              if (!confirming) {
                                setState(() => confirming = true);
                                return;
                              }
                              submitted = true;
                              Navigator.pop(context, selected);
                            },
                      child: Text(
                        confirming
                            ? p.t('confirm')
                            : (p.tr ? 'Depoya taşı' : 'Move to storage'),
                        style: actionStyle,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
