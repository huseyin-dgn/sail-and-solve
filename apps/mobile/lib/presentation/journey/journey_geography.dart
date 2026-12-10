import 'dart:math' as math;

import 'package:game_core/game_core.dart';

part 'journey_catalog.g.dart';
part 'journey_visuals.g.dart';

/// Visual geography is independent of campaign versioning and persisted saves.
final class JourneyText {
  const JourneyText(this.tr, this.en);
  final String tr, en;
  String resolve(bool turkish) => turkish ? tr : en;
}

final class GeoBounds {
  const GeoBounds(this.west, this.south, this.east, this.north);
  // East can exceed 180: the Pacific is one continuous camera, not two maps.
  final double west, south, east, north;
  double unwrap(double longitude) =>
      longitude + 360 * (((west + east) / 2 - longitude) / 360).round();
  double get centerLatitude => (south + north) / 2;
  double get centerLongitude => (west + east) / 2;
  double get aspectRatio =>
      (east - west) *
      math.cos(centerLatitude * math.pi / 180) /
      (north - south);
  (double, double) project(double latitude, double longitude) => (
    (unwrap(longitude) - west) / (east - west),
    (north - latitude) / (north - south),
  );
  bool contains(double latitude, double longitude) {
    final (x, y) = project(latitude, longitude);
    return x >= 0 && x <= 1 && y >= 0 && y <= 1;
  }
}

final class JourneyRegion {
  const JourneyRegion({
    required this.id,
    required this.title,
    required this.description,
    required this.bounds,
    required this.plannedLevelCount,
    required this.locations,
    this.seaLabels = const [],
    this.coverAsset,
  });
  final String id;
  final JourneyText title, description;
  final String? coverAsset;
  final GeoBounds bounds;
  final int plannedLevelCount;
  final List<JourneyLocation> locations;
  final List<JourneyMapLabel> seaLabels;
  bool get northPolar => journeyPolarRegionIds.contains(id);
  double get mapAspectRatio => northPolar ? 1 : bounds.aspectRatio;
  String geometryAsset(String lod) =>
      'assets/maps/$id${northPolar ? '_polar' : ''}_$lod.jgm';
  (double, double) projectOnMap(double latitude, double longitude) {
    if (!northPolar) return bounds.project(latitude, longitude);
    final radius = (90 - latitude) / (90 - bounds.south);
    final theta = longitude * math.pi / 180;
    return (
      .5 + .5 * radius * math.sin(theta),
      .5 + .5 * radius * math.cos(theta),
    );
  }
}

final class JourneyMapLabel {
  const JourneyMapLabel(this.name, this.latitude, this.longitude);
  final JourneyText name;
  final double latitude, longitude;
}

enum JourneyLocationAvailability { planned, configured }

final class JourneyLocation {
  const JourneyLocation({
    required this.id,
    required this.regionId,
    required this.displayOrder,
    required this.country,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.sourceId,
    this.harborAsset,
  });
  final String id, regionId, country, sourceId;
  final JourneyText name;
  final int displayOrder;
  final double latitude, longitude;
  final String? harborAsset;
  String? get sceneAsset => harborAsset ?? journeyHarborScenes[id];
}

/// Resolve only explicit stable bindings against the active campaign. A future
/// campaign entry cannot accidentally inherit another location by list index.
final class JourneyRegionProgress {
  JourneyRegionProgress(this.region, this.campaign, this.progress);
  final JourneyRegion region;
  final JourneyCampaign campaign;
  final JourneyProgress progress;

  JourneyLevel? levelFor(JourneyLocation location) => campaign.levels
      .where((level) => journeyLevelLocations[level.id.value] == location.id)
      .firstOrNull;
  JourneyLocationAvailability availability(JourneyLocation location) =>
      levelFor(location) == null
      ? JourneyLocationAvailability.planned
      : JourneyLocationAvailability.configured;
  List<JourneyLevel> get levels => [
    for (final location in region.locations)
      if (levelFor(location) case final level?) level,
  ];
  int get completed =>
      levels.where((l) => campaign.completed(progress, l)).length;
  int get stars => levels.fold(0, (n, l) => n + (progress.bestStars(l) ?? 0));
  int get maximumStars =>
      levels.where((l) => l.stars != null).length * JourneyStarAward.maximum;
  int get configured =>
      levels.where((l) => l.status != JourneyContentStatus.unavailable).length;
  int get unlocked =>
      levels.where((l) => campaign.unlocked(progress, l.id)).length;
  int get planned => region.plannedLevelCount - configured;
  JourneyLevel? get nextPlayable {
    final ids = region.locations.map((location) => location.id).toSet();
    final ordered = campaign.levels.where(
      (level) => ids.contains(journeyLevelLocations[level.id.value]),
    );
    return ordered
            .where(
              (level) =>
                  campaign.unlocked(progress, level.id) &&
                  !campaign.completed(progress, level),
            )
            .firstOrNull ??
        ordered
            .where((level) => campaign.unlocked(progress, level.id))
            .firstOrNull;
  }
}
