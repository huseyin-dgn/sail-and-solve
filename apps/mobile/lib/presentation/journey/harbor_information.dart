// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../widgets/harbor_support_page.dart';
import 'journey_geography.dart';

part 'harbor_information.g.dart';

final class JourneyHarborInformation {
  const JourneyHarborInformation({
    required this.description,
    this.facts = const [],
    required this.sourceIds,
    this.country,
  });
  final JourneyText description;
  final List<JourneyText> facts;
  final List<String> sourceIds;
  final JourneyText? country;
}

final class JourneyHarborSource {
  const JourneyHarborSource(this.title, this.url);
  final String title, url;
}

/// Local, text-only content. Reading a planned/locked port never authorizes play
/// or performs network requests, image loads, or progression writes.
Future<void> showJourneyHarborInformation(
  BuildContext context,
  JourneyRegion region,
  JourneyLocation location,
  bool tr,
) {
  final information = journeyHarborInformation[location.id];
  final country =
      information?.country?.resolve(tr) ??
      (tr
          ? journeyCountryNamesTr[location.country] ?? location.country
          : location.country);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: HarborSupportColors.deep,
    barrierLabel: tr ? 'Liman bilgisini kapat' : 'Close harbor information',
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * .82,
      ),
      child: SingleChildScrollView(
        key: ValueKey('journey-harbor-information-${location.id}'),
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 +
              MediaQuery.viewInsetsOf(sheetContext).bottom +
              MediaQuery.paddingOf(sheetContext).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      '${location.displayOrder}. ${location.name.resolve(tr)}',
                      style: const TextStyle(
                        color: HarborSupportColors.gold,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('journey-harbor-info-close'),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  tooltip: MaterialLocalizations.of(sheetContext)
                      .closeButtonTooltip,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: HarborSupportColors.gold,
                  ),
                ),
              ],
            ),
            Text(
              '$country · ${region.title.resolve(tr)}',
              style: const TextStyle(
                color: HarborSupportColors.muted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              information?.description.resolve(tr) ??
                  region.description.resolve(tr),
              style: const TextStyle(
                color: HarborSupportColors.text,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            if (information != null) ...[
              for (final fact in information.facts)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '• ${fact.resolve(tr)}',
                    style: const TextStyle(
                      color: HarborSupportColors.text,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Theme(
                data: Theme.of(sheetContext)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    tr ? 'Kaynaklar' : 'Sources',
                    style: const TextStyle(
                      color: HarborSupportColors.gold,
                      fontSize: 13,
                    ),
                  ),
                  iconColor: HarborSupportColors.gold,
                  collapsedIconColor: HarborSupportColors.gold,
                  children: [
                    for (final id in information.sourceIds)
                      if (journeyHarborSources[id] case final source?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SelectableText(
                            '${source.title}\n${source.url.replaceAll('{wpi}', location.id.substring(4))}',
                            style: const TextStyle(
                              color: HarborSupportColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
