// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../widgets/harbor_support_page.dart';
import 'journey_geography.dart';

part 'harbor_information.g.dart';

final class JourneyHarborInformation {
  const JourneyHarborInformation({
    required this.description,
    this.facts = const [],
    this.didYouKnow,
    this.didYouKnowTitle,
    required this.sourceIds,
    this.country,
  });
  final JourneyText description;
  final List<JourneyText> facts;
  final JourneyText? didYouKnow;
  final JourneyText? didYouKnowTitle;
  final List<String> sourceIds;
  final JourneyText? country;
}

final class JourneyHarborSource {
  const JourneyHarborSource(this.title, this.url);
  final String title, url;
}

const _headingStyle = TextStyle(
  color: HarborSupportColors.gold,
  fontSize: 16,
  fontWeight: FontWeight.w800,
);
const _bodyStyle = TextStyle(
  color: HarborSupportColors.text,
  fontSize: 15,
  height: 1.5,
);

/// Reuse the card's existing image. Missing art is explicitly a placeholder,
/// not an unrelated harbor or an invented photograph.
class _HarborHeaderImage extends StatelessWidget {
  const _HarborHeaderImage({required this.location, required this.tr});
  final JourneyLocation location;
  final bool tr;

  Widget _placeholder() => const ColoredBox(
    color: HarborSupportColors.panel,
    child: Center(
      child: Icon(Icons.anchor_rounded, color: HarborSupportColors.gold),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: location.sceneAsset == null
        ? (tr ? 'Liman görseli hazırlanıyor' : 'Harbor artwork pending')
        : location.name.resolve(tr),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 2,
        child: location.sceneAsset != null
            ? Image.asset(
                location.sceneAsset!,
                key: ValueKey('journey-harbor-info-image-${location.id}'),
                fit: BoxFit.cover,
                cacheWidth: 480,
                filterQuality: FilterQuality.low,
                errorBuilder: (context, error, stack) => _placeholder(),
              )
            : _placeholder(),
      ),
    ),
  );
}

/// Offline content and the already packaged scene. Reading a planned/locked
/// port never authorizes play, performs a network request or writes progress.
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
        maxHeight: MediaQuery.sizeOf(sheetContext).height * .86,
        maxWidth: 640,
      ),
      child: SingleChildScrollView(
        key: ValueKey('journey-harbor-information-${location.id}'),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          20 + MediaQuery.paddingOf(sheetContext).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                final compactHeader =
                    bounds.maxWidth < 360 &&
                    MediaQuery.textScalerOf(context).scale(20) > 26;
                final closeButton = IconButton(
                  key: const ValueKey('journey-harbor-info-close'),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  tooltip: MaterialLocalizations.of(sheetContext)
                      .closeButtonTooltip,
                  style: IconButton.styleFrom(
                    backgroundColor: HarborSupportColors.panel,
                    foregroundColor: HarborSupportColors.gold,
                  ),
                  icon: const Icon(Icons.close_rounded),
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: compactHeader
                          ? 64
                          : (bounds.maxWidth * .34)
                                .clamp(64.0, 128.0)
                                .toDouble(),
                      child: Column(
                        children: [
                          _HarborHeaderImage(location: location, tr: tr),
                          if (compactHeader) ...[
                            const SizedBox(height: 8),
                            closeButton,
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr
                                ? '${location.displayOrder}. Bölüm'
                                : 'Chapter ${location.displayOrder}',
                            style: const TextStyle(
                              color: HarborSupportColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            header: true,
                            child: Text(
                              location.name.resolve(tr),
                              key: const ValueKey('journey-harbor-info-title'),
                              style: const TextStyle(
                                color: HarborSupportColors.gold,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            country,
                            style: const TextStyle(
                              color: HarborSupportColors.muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            region.title.resolve(tr),
                            style: const TextStyle(
                              color: HarborSupportColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!compactHeader) closeButton,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const Divider(color: Color(0xFF355462)),
            const SizedBox(height: 8),
            Semantics(
              header: true,
              child: Text(
                tr ? 'Liman hakkında' : 'About the harbor',
                style: _headingStyle,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              information?.description.resolve(tr) ??
                  region.description.resolve(tr),
              style: _bodyStyle,
            ),
            if (information?.didYouKnow case final fact?) ...[
              const SizedBox(height: 16),
              Container(
                key: const ValueKey('journey-harbor-did-you-know'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HarborSupportColors.panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: HarborSupportColors.gold.withValues(alpha: .35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_outline,
                          color: HarborSupportColors.gold,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              tr ? 'Biliyor muydun?' : 'Did you know?',
                              style: _headingStyle,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (information?.didYouKnowTitle case final title?) ...[
                      Semantics(
                        header: true,
                        child: Text(title.resolve(tr), style: _headingStyle),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(fact.resolve(tr), style: _bodyStyle),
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
