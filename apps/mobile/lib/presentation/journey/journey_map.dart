import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/harbor_support_page.dart';
import 'journey_geography.dart';
import 'journey_map_layout.dart';

/// A bounded camera: every viewport corner stays inside the geographic scene.
/// Only the viewing transform changes; geography and marker coordinates do not.
final class JourneyMapCamera {
  JourneyMapCamera({
    required this.viewport,
    required double aspectRatio,
    this.maximumScale = maximumZoom,
  }) : assert(viewport.width > 0 && viewport.height > 0 && aspectRatio > 0),
       scene = Size(
         math.max(viewport.width, viewport.height * aspectRatio),
         math.max(viewport.height, viewport.width / aspectRatio),
       ),
       mapRect = null;

  /// Fit the complete route, preserving the geographic raster's aspect ratio.
  /// The rest of the window uses the existing world vector as geographic context.
  JourneyMapCamera.fitted({
    required this.viewport,
    required double aspectRatio,
    required Rect extent,
    double padding = 23,
    double labelHeadroom = 0,
  }) : scene = viewport,
       maximumScale = maximumZoom,
       mapRect = _fit(viewport, aspectRatio, extent, padding, labelHeadroom);

  static Rect _fit(
    Size viewport,
    double aspect,
    Rect extent,
    double padding,
    double labelHeadroom,
  ) {
    final unit = math.min(
      (viewport.width - padding * 2) / (extent.width * aspect),
      (viewport.height - padding * 2 - labelHeadroom) / extent.height,
    );
    final size = Size(unit * aspect, unit);
    return Rect.fromLTWH(
      viewport.width / 2 - extent.center.dx * size.width,
      (viewport.height + labelHeadroom) / 2 - extent.center.dy * size.height,
      size.width,
      size.height,
    );
  }

  final Rect? mapRect;
  Rect get geographicRect => mapRect ?? (Offset.zero & scene);
  final Size viewport, scene;
  final double maximumScale;
  static const maximumZoom = 8.0;

  Matrix4 clamp(Matrix4 value) {
    final rawScale = value.getMaxScaleOnAxis();
    final scale = rawScale.isFinite ? rawScale.clamp(1.0, maximumScale) : 1.0;
    double translation(double value, double minimum) =>
        value.isFinite ? value.clamp(minimum, 0.0) : 0;
    return Matrix4.identity()
      ..translateByDouble(
        translation(
          value.storage[12],
          math.min(0, viewport.width - scene.width * scale),
        ),
        translation(
          value.storage[13],
          math.min(0, viewport.height - scene.height * scale),
        ),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Matrix4 centered({double scale = 1, Offset focus = const Offset(.5, .5)}) =>
      clamp(
        Matrix4.identity()
          ..translateByDouble(
            viewport.width / 2 - focus.dx * scene.width * scale,
            viewport.height / 2 - focus.dy * scene.height * scale,
            0,
            1,
          )
          ..scaleByDouble(scale, scale, 1, 1),
      );
}

/// A bounded cache of shared immutable, normalized paths. ART-10 and ART-11 use
/// the same asset future/path; selection never parses or projects land again.
final class JourneyMapGeometry {
  JourneyMapGeometry(
    this.path,
    this.bytes,
    this.prepareMicroseconds, [
    this.segments = const [],
  ]);
  final List<(Offset, Offset)> segments;
  final Path path;
  final int bytes, prepareMicroseconds;
  static final _cache = <String, Future<JourneyMapGeometry>>{};
  static int get cachedAssets => _cache.length;
  @visibleForTesting
  static void clearTestCache() => _cache.clear();
  static Future<JourneyMapGeometry> load(String asset) {
    final cached = _cache.remove(asset);
    if (cached != null) {
      _cache[asset] = cached;
      return cached;
    }
    final future = _read(asset);
    _cache[asset] = future;
    if (_cache.length > 5) _cache.remove(_cache.keys.first);
    // Failed loads can be retried on a subsequent visit.
    future.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (identical(_cache[asset], future)) _cache.remove(asset);
      },
    );
    return future;
  }

  static Future<JourneyMapGeometry> _read(String asset) async {
    final data = await rootBundle.load(asset);
    final watch = Stopwatch()..start();
    if (data.lengthInBytes < 8 ||
        data.getUint32(0, Endian.little) !=
            (asset.endsWith('.jrt') ? 0x3154524a : 0x314d474a)) {
      throw const FormatException('Invalid Journey geometry');
    }
    final path = Path()..fillType = PathFillType.evenOdd;
    final segments = <(Offset, Offset)>[];
    var offset = 8;
    for (var ring = 0; ring < data.getUint32(4, Endian.little); ring++) {
      final count = data.getUint32(offset, Endian.little);
      offset += 4;
      Offset? previous;
      for (var point = 0; point < count; point++) {
        final x = data.getFloat32(offset, Endian.little);
        final y = data.getFloat32(offset + 4, Endian.little);
        offset += 8;
        final current = Offset(x, y);
        if (asset.endsWith('.jrt') && previous != null) {
          segments.add((previous, current));
        }
        previous = current;
        if (point == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (!asset.endsWith('.jrt')) path.close();
    }
    if (offset != data.lengthInBytes)
      throw const FormatException('Trailing map data');
    return JourneyMapGeometry(
      path,
      data.lengthInBytes,
      watch.elapsedMicroseconds,
      segments,
    );
  }
}

class JourneyGeographicMap extends StatefulWidget {
  const JourneyGeographicMap({
    required this.region,
    required this.tr,
    this.world = false,
    this.compact = false,
    this.selectedLocationId,
    this.onLocationSelected,
    this.progress,
    super.key,
  });
  final JourneyRegion region;
  final bool tr, world, compact;
  final String? selectedLocationId;
  final ValueChanged<JourneyLocation>? onLocationSelected;
  final JourneyRegionProgress? progress;

  @override
  State<JourneyGeographicMap> createState() => _JourneyGeographicMapState();
}

class _JourneyGeographicMapState extends State<JourneyGeographicMap> {
  final _transform = TransformationController();
  bool _detail = false;
  bool _clamping = false, _needsInitialCamera = true;
  int _cameraGeneration = 0;
  JourneyMapCamera? _camera;
  Object? _annotationKey;
  JourneyMapAnnotations? _annotationCache;
  final _textSizes = <(String, double, double), Size>{};
  late Future<JourneyMapGeometry> _geometry;
  late Future<JourneyMapGeometry> _routes;
  String get _asset => widget.world && !widget.region.northPolar
      ? 'assets/maps/world.jgm'
      : widget.region.geometryAsset(_detail ? 'detail' : 'overview');
  @override
  void initState() {
    super.initState();
    _geometry = JourneyMapGeometry.load(_asset);
    _routes = JourneyMapGeometry.load(
      widget.world
          ? 'assets/maps/world.jgm'
          : 'assets/maps/${widget.region.id}.jrt',
    );
    _transform.addListener(_changed);
  }

  @override
  void didUpdateWidget(JourneyGeographicMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.region.id != widget.region.id ||
        oldWidget.world != widget.world ||
        oldWidget.compact != widget.compact) {
      _detail = false;
      _geometry = JourneyMapGeometry.load(_asset);
      _routes = JourneyMapGeometry.load(
        widget.world
            ? 'assets/maps/world.jgm'
            : 'assets/maps/${widget.region.id}.jrt',
      );
      _needsInitialCamera = true;
    }
    if (oldWidget.selectedLocationId != widget.selectedLocationId &&
        !widget.world &&
        _transform.value.getMaxScaleOnAxis() > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setZoom(_transform.value.getMaxScaleOnAxis());
      });
    }
  }

  void _changed() {
    if (_clamping) return;
    final camera = _camera;
    if (camera != null) {
      final clamped = camera.clamp(_transform.value);
      if (!_sameTransform(clamped, _transform.value)) {
        _clamping = true;
        _transform.value = clamped;
        _clamping = false;
      }
    }
    final detail = _transform.value.getMaxScaleOnAxis() > 2;
    setState(() {
      if (detail != _detail && !widget.world) {
        _detail = detail;
        _geometry = JourneyMapGeometry.load(_asset);
      }
    });
  }

  Size _labelSize(BuildContext context, String name, {double maxWidth = 142}) {
    final scaler = MediaQuery.textScalerOf(context);
    final key = (name, scaler.scale(11), maxWidth);
    return _textSizes.putIfAbsent(key, () {
      if (_textSizes.length >= 40) _textSizes.remove(_textSizes.keys.first);
      final painter = TextPainter(
        text: TextSpan(text: name, style: _portLabelStyle),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      final size = Size(
        painter.width.ceilToDouble() + 16,
        painter.height.ceilToDouble() + 10,
      );
      painter.dispose();
      return size;
    });
  }

  static const _portLabelStyle = TextStyle(
    inherit: false,
    height: 1.15,
    color: Color(0xFFFFEBC4),
    fontFamily: 'Roboto',
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );

  bool _sameTransform(Matrix4 a, Matrix4 b) {
    for (var i = 0; i < 16; i++) {
      if (!b.storage[i].isFinite || (a.storage[i] - b.storage[i]).abs() > 1e-7)
        return false;
    }
    return true;
  }

  Matrix4 _initialCamera(JourneyMapCamera camera) {
    if (!widget.world || widget.region.northPolar) return camera.centered();
    final bounds = widget.region.bounds;
    final extent = Rect.fromLTWH(
      .5 - (bounds.east - bounds.west) / 720,
      (85 - bounds.north) / 170,
      (bounds.east - bounds.west) / 360,
      (bounds.north - bounds.south) / 170,
    );
    final zoom = math
        .min(
          camera.viewport.width / (extent.width * camera.scene.width * 1.02),
          camera.viewport.height / (extent.height * camera.scene.height * 1.02),
        )
        .clamp(1.0, camera.maximumScale);
    return camera.centered(scale: zoom, focus: extent.center);
  }

  // The world locator is a static inset. Fit its highlighted geographic
  // extent directly into the actual viewport, not the gesture camera (whose
  // zoom and pan clamps are intended for the interactive regional map).
  Rect _worldDrawingRect(JourneyMapCamera camera) {
    final source = camera.geographicRect;
    final focus = widget.region.northPolar
        ? source
        : _worldFocus(widget.region.bounds, source);
    final viewport = camera.viewport;
    if (focus.isEmpty || viewport.isEmpty) return source;
    final scale =
        .96 *
        math.min(viewport.width / focus.width, viewport.height / focus.height);
    final center = viewport.center(Offset.zero);
    return Rect.fromLTWH(
      center.dx + (source.left - focus.center.dx) * scale,
      center.dy + (source.top - focus.center.dy) * scale,
      source.width * scale,
      source.height * scale,
    );
  }

  JourneyMapCamera _layoutCamera(Size viewport, JourneyMapGeometry? routes) {
    var extent = const Rect.fromLTWH(.5, .5, .001, .001);
    if (!widget.world) {
      final points = widget.region.locations.map((l) {
        final (x, y) = widget.region.projectOnMap(l.latitude, l.longitude);
        return Offset(x, y);
      }).toList();
      extent = Rect.fromPoints(points.first, points.first);
      for (final point in points) {
        extent = extent.expandToInclude(Rect.fromPoints(point, point));
      }
      if (routes != null)
        extent = extent.expandToInclude(routes.path.getBounds());
    }
    final previous = _camera;
    final next = widget.world && widget.region.northPolar
        ? JourneyMapCamera.fitted(
            viewport: viewport,
            aspectRatio: 1,
            extent: const Rect.fromLTWH(0, 0, 1, 1),
            padding: 0,
          )
        : widget.world
        ? JourneyMapCamera(
            viewport: viewport,
            aspectRatio:
                360 /
                170 *
                math.cos(widget.region.bounds.centerLatitude * math.pi / 180),
            maximumScale: 24,
          )
        : JourneyMapCamera.fitted(
            viewport: viewport,
            aspectRatio: widget.region.mapAspectRatio,
            extent: extent,
            labelHeadroom: widget.compact ? 0 : 32,
          );
    if (previous?.viewport == viewport &&
        previous?.geographicRect == next.geographicRect &&
        !_needsInitialCamera)
      return previous!;
    final reset =
        _needsInitialCamera ||
        previous == null ||
        _transform.value.getMaxScaleOnAxis() <= 1.00001;
    final oldCenter = previous == null
        ? Offset.zero
        : _transform.toScene(previous.viewport.center(Offset.zero));
    final oldRect = previous?.geographicRect ?? next.geographicRect;
    final geographicCenter = Offset(
      (oldCenter.dx - oldRect.left) / oldRect.width,
      (oldCenter.dy - oldRect.top) / oldRect.height,
    );
    final focus = Offset(
      (next.geographicRect.left +
              geographicCenter.dx * next.geographicRect.width) /
          next.scene.width,
      (next.geographicRect.top +
              geographicCenter.dy * next.geographicRect.height) /
          next.scene.height,
    );
    final matrix = reset
        ? _initialCamera(next)
        : next.centered(
            scale: _transform.value.getMaxScaleOnAxis(),
            focus: focus,
          );
    _camera = next;
    final generation = ++_cameraGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _cameraGeneration) return;
      _needsInitialCamera = false;
      _transform.value = matrix;
    });
    return next;
  }

  @override
  void dispose() {
    _transform.removeListener(_changed);
    _transform.dispose();
    super.dispose();
  }

  void _zoom(double factor, Size viewport) {
    _setZoom((_transform.value.getMaxScaleOnAxis() * factor).clamp(1.0, 8.0));
  }

  void _setZoom(double scale) {
    final camera = _camera;
    if (camera == null || widget.world) return;
    if (scale <= 1.00001) {
      _transform.value = _initialCamera(camera);
      return;
    }
    final id =
        widget.selectedLocationId ??
        journeyLevelLocations[widget.progress?.nextPlayable?.id.value];
    final location =
        widget.region.locations.where((p) => p.id == id).firstOrNull ??
        widget.region.locations.first;
    final (x, y) = widget.region.projectOnMap(
      location.latitude,
      location.longitude,
    );
    final rect = camera.geographicRect;
    _transform.value = camera.centered(
      scale: scale,
      focus: Offset(
        (rect.left + x * rect.width) / camera.scene.width,
        (rect.top + y * rect.height) / camera.scene.height,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: HarborSupportColors.deep,
      borderRadius: BorderRadius.circular(22),
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: HarborSupportColors.gold, width: 1.7),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(21),
      child: FutureBuilder<JourneyMapGeometry>(
        future: _routes,
        builder: (context, routeSnapshot) => LayoutBuilder(
          builder: (context, box) {
            final viewport = Size(box.maxWidth, box.maxHeight);
            final camera = _layoutCamera(viewport, routeSnapshot.data);
            // The locator is static and always fits its region in this window.
            final rect = widget.world
                ? _worldDrawingRect(camera)
                : camera.geographicRect;
            Offset project(JourneyLocation location) {
              final (x, y) = widget.region.projectOnMap(
                location.latitude,
                location.longitude,
              );
              return MatrixUtils.transformPoint(
                _transform.value,
                Offset(rect.left + x * rect.width, rect.top + y * rect.height),
              );
            }

            final selectedId =
                widget.selectedLocationId ??
                journeyLevelLocations[widget
                    .progress
                    ?.nextPlayable
                    ?.id
                    .value] ??
                widget.region.locations.first.id;
            final points = widget.world
                ? <JourneyLocation, Offset>{}
                : {for (final l in widget.region.locations) l: project(l)};
            final routeTransform = _transform.value.clone()
              ..translateByDouble(rect.left, rect.top, 0, 1)
              ..scaleByDouble(rect.width, rect.height, 1, 1);
            final routeSegments = <(Offset, Offset)>[
              if (!widget.world)
                for (final (a, b)
                    in routeSnapshot.data?.segments ?? <(Offset, Offset)>[])
                  (
                    MatrixUtils.transformPoint(routeTransform, a),
                    MatrixUtils.transformPoint(routeTransform, b),
                  ),
            ];
            final annotationKey = (
              widget.region.id,
              viewport,
              widget.compact,
              selectedId,
              widget.tr,
              MediaQuery.textScalerOf(context).scale(11),
              _transform.value.storage[0],
              _transform.value.storage[12],
              _transform.value.storage[13],
              routeSnapshot.data,
            );
            final cachedAnnotations = _annotationKey == annotationKey;
            final annotations = cachedAnnotations
                ? _annotationCache!
                : JourneyMapAnnotations(
                    viewport: viewport,
                    points: points,
                    compact: widget.compact,
                    selectedId: selectedId,
                    routes: routeSegments,
                  );
            if (!cachedAnnotations && !widget.world && !widget.compact) {
              annotations.addOverviewLabels({
                for (final location in widget.region.locations)
                  location: _labelSize(
                    context,
                    location.name.resolve(widget.tr),
                  ),
              });
              // Preserve the normal full-name layout whenever it fits. On a
              // narrow phone, retry with a smaller text width, not smaller text.
              // Keep the best collision-free result and the original anchors.
              if (MediaQuery.sizeOf(context).width <= 340 &&
                  viewport.width <= 320 &&
                  annotations.labels.length < 3) {
                var best = Map.of(annotations.labels);
                for (final width in [112.0, 88.0, 64.0]) {
                  annotations.labels.clear();
                  annotations.addOverviewLabels({
                    for (final location in widget.region.locations)
                      location: _labelSize(
                        context,
                        location.name.resolve(widget.tr),
                        maxWidth: width,
                      ),
                  });
                  if (annotations.labels.length > best.length) {
                    best = Map.of(annotations.labels);
                  }
                  if (best.length == 3) break;
                }
                annotations.labels
                  ..clear()
                  ..addAll(best);
              }
            }
            _annotationKey = annotationKey;
            _annotationCache = annotations;
            final terrain = widget.world
                ? 'assets/maps/world_relief.webp'
                : 'assets/maps/${widget.region.id}_relief_${_detail ? 'detail' : 'overview'}.webp';
            return GestureDetector(
              onTapUp: widget.world
                  ? null
                  : (details) {
                      final candidates = annotations.badges.entries.toList()
                        ..sort(
                          (a, b) => (a.value - details.localPosition)
                              .distanceSquared
                              .compareTo(
                                (b.value - details.localPosition)
                                    .distanceSquared,
                              ),
                        );
                      final nearest = candidates.firstOrNull;
                      if (nearest != null &&
                          (nearest.value - details.localPosition).distance <=
                              24) {
                        widget.onLocationSelected?.call(nearest.key);
                      }
                    },
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 0,
                    child: InteractiveViewer(
                      key: const ValueKey('journey-map-viewport'),
                      transformationController: widget.world
                          ? null
                          : _transform,
                      panEnabled: false,
                      scaleEnabled: false,
                      constrained: false,
                      alignment: Alignment.topLeft,
                      boundaryMargin: EdgeInsets.zero,
                      minScale: 1,
                      maxScale: camera.maximumScale,
                      child: SizedBox.fromSize(
                        size: widget.world ? viewport : camera.scene,
                        child: RepaintBoundary(
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(
                                child: FutureBuilder<JourneyMapGeometry>(
                                  future: _geometry,
                                  builder: (context, snapshot) => CustomPaint(
                                    painter: _LandPainter(snapshot.data, rect),
                                  ),
                                ),
                              ),
                              if (!widget.region.northPolar)
                                _WorldContext(
                                  region: widget.region,
                                  rect: rect,
                                  world: widget.world,
                                ),
                              if (widget.world && !widget.region.northPolar)
                                Positioned.fromRect(
                                  key: const ValueKey(
                                    'journey-map-world-focus',
                                  ),
                                  rect: _worldFocus(widget.region.bounds, rect),
                                  child: _FeatheredRelief(
                                    asset:
                                        'assets/maps/${widget.region.id}_relief_overview.webp',
                                    decodeWidth: 768,
                                  ),
                                ),
                              if (widget.world && widget.region.northPolar)
                                Positioned.fromRect(
                                  key: const ValueKey(
                                    'journey-map-world-focus',
                                  ),
                                  rect: rect,
                                  child: _ReliefTile(
                                    asset:
                                        'assets/maps/${widget.region.id}_relief_overview.webp',
                                    decodeWidth: 768,
                                  ),
                                ),
                              if (!widget.world)
                                Positioned.fromRect(
                                  key: const ValueKey(
                                    'journey-map-source-tile',
                                  ),
                                  rect: rect,
                                  child: _FeatheredRelief(
                                    asset: terrain,
                                    decodeWidth: _detail
                                        ? (widget.region.northPolar
                                              ? 1024
                                              : 1536)
                                        : 768,
                                  ),
                                ),
                              if (!widget.world)
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _DecorativeRoutePainter(
                                      routeSnapshot.data,
                                      rect,
                                    ),
                                  ),
                                ),
                              if (widget.world && !widget.region.northPolar)
                                Positioned.fromRect(
                                  key: const ValueKey(
                                    'journey-locator-region-highlight',
                                  ),
                                  rect: _worldFocus(widget.region.bounds, rect),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        radius: 1,
                                        colors: [
                                          HarborSupportColors.gold.withValues(
                                            alpha: .12,
                                          ),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!widget.world)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: viewport.height,
                      child: ClipRect(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _LocationLeaders(
                                    annotations,
                                    selectedId,
                                  ),
                                ),
                              ),
                            ),
                            for (final entry in annotations.badges.entries)
                              _numberBadge(
                                entry.key,
                                entry.value,
                                selectedId,
                                annotations.diameter,
                              ),
                            for (final entry in annotations.labels.entries)
                              Positioned.fromRect(
                                rect: entry.value,
                                child: IgnorePointer(
                                  child: Container(
                                    key: ValueKey(
                                      'journey-map-label-${entry.key.id}',
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xF2042C3D),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xBFE7BD70),
                                        width: .7,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x6600192B),
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      entry.key.name.resolve(widget.tr),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _portLabelStyle,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    right: widget.world ? 8 : null,
                    left: widget.world ? null : 8,
                    top: 7,
                    child: const IgnorePointer(
                      child: SizedBox(
                        width: 27,
                        height: 34,
                        child: _MapCompass(),
                      ),
                    ),
                  ),
                  if (widget.world)
                    Positioned(
                      left: 9,
                      bottom: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: HarborSupportColors.deep.withValues(
                            alpha: .85,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: HarborSupportColors.gold,
                            width: .8,
                          ),
                        ),
                        child: Text(
                          widget.tr ? 'Dünya Haritası' : 'World Map',
                          style: const TextStyle(
                            color: HarborSupportColors.text,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (!widget.world)
                    Positioned(
                      right: 5,
                      top: 5,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _mapControl(
                            'journey-map-zoom-out',
                            widget.tr ? 'Uzaklaştır' : 'Zoom out',
                            Icons.remove,
                            () => _zoom(1 / 1.5, viewport),
                          ),
                          _mapControl(
                            'journey-map-zoom-in',
                            widget.tr ? 'Yakınlaştır' : 'Zoom in',
                            Icons.add,
                            () => _zoom(1.5, viewport),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _numberBadge(
    JourneyLocation location,
    Offset center,
    String selectedId,
    double diameter,
  ) {
    final level = widget.progress?.levelFor(location);
    final open =
        level != null &&
        widget.progress!.campaign.unlocked(widget.progress!.progress, level.id);
    final completed =
        level != null &&
        widget.progress!.campaign.completed(widget.progress!.progress, level);
    final selected = location.id == selectedId;
    final gold = level != null && (selected || open) && !completed;
    final status = level == null
        ? (widget.tr ? 'Planlanan' : 'Planned')
        : completed
        ? (widget.tr ? 'Tamamlandı' : 'Completed')
        : open
        ? (widget.tr ? 'Açık' : 'Available')
        : (widget.tr ? 'Kilitli' : 'Locked');
    return Positioned(
      left: center.dx - 16,
      top: center.dy - 16,
      child: Semantics(
        button: true,
        selected: selected,
        label:
            '${location.displayOrder}. ${location.name.resolve(widget.tr)} · $status',
        child: TooltipVisibility(
          visible: !widget.compact,
          child: Tooltip(
            message: '${location.name.resolve(widget.tr)} · $status',
            child: Semantics(
              key: ValueKey('journey-map-pin-${location.id}'),
              onTap: () => widget.onLocationSelected?.call(location),
              child: SizedBox(
                width: 32,
                height: 32,
                child: Center(
                  child: Container(
                    key: ValueKey('journey-map-number-${location.id}'),
                    width: diameter,
                    height: diameter,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: completed
                          ? const Color(0xFFB7353F)
                          : gold
                          ? const Color(0xFFF4CD78)
                          : const Color(0xF0174356),
                      border: Border.all(
                        color: selected || gold
                            ? const Color(0xFFFFF1C5)
                            : const Color(0xFFD3E0DC),
                        width: selected ? 2 : 1,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x8800192B), blurRadius: 2),
                      ],
                    ),
                    child: Text(
                      '${location.displayOrder}',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: gold
                            ? HarborSupportColors.deep
                            : HarborSupportColors.text,
                        fontFamily: 'Roboto',
                        fontSize: widget.compact ? 9 : 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mapControl(
    String key,
    String label,
    IconData icon,
    VoidCallback action, {
    bool active = false,
  }) => SizedBox(
    width: 40,
    height: 38,
    child: IconButton(
      key: ValueKey(key),
      tooltip: label,
      onPressed: action,
      style: IconButton.styleFrom(
        backgroundColor: HarborSupportColors.deep.withValues(alpha: .94),
        foregroundColor: active
            ? HarborSupportColors.text
            : HarborSupportColors.gold,
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
        side: BorderSide(
          color: HarborSupportColors.gold.withValues(alpha: .65),
          width: .7,
        ),
      ),
      icon: Icon(icon, size: 18),
    ),
  );
}

class _CompassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .58), r = size.width * .43;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xCC032738));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = HarborSupportColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 1.57079632679);
      canvas.drawPath(
        Path()
          ..moveTo(0, -r * .85)
          ..lineTo(r * .18, 0)
          ..lineTo(0, r * .28)
          ..lineTo(-r * .18, 0)
          ..close(),
        Paint()
          ..color = i.isEven
              ? const Color(0xFFFFE7A9)
              : HarborSupportColors.gold,
      );
      canvas.restore();
    }
    final text = TextPainter(
      text: const TextSpan(
        text: 'N',
        style: TextStyle(
          fontSize: 8,
          color: HarborSupportColors.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(c.dx - text.width / 2, 0));
    text.dispose();
  }

  @override
  bool shouldRepaint(_CompassPainter old) => false;
}

class _DecorativeRoutePainter extends CustomPainter {
  _DecorativeRoutePainter(this.geometry, this.rect);
  final JourneyMapGeometry? geometry;
  final Rect rect;
  static final _cache = <JourneyMapGeometry, Map<Size, Path>>{};
  Path dashed(JourneyMapGeometry g) {
    final sizes = _cache.putIfAbsent(g, () => {});
    if (sizes.containsKey(rect.size)) return sizes[rect.size]!;
    if (_cache.length > 5) _cache.remove(_cache.keys.first);
    if (sizes.length >= 2) sizes.remove(sizes.keys.first);
    final transformed = g.path.transform(
      (Matrix4.identity()..scaleByDouble(rect.width, rect.height, 1, 1))
          .storage,
    );
    final result = Path();
    for (final metric in transformed.computeMetrics()) {
      for (var offset = 0.0; offset < metric.length; offset += 9)
        result.addPath(
          metric.extractPath(offset, (offset + 5).clamp(0, metric.length)),
          Offset.zero,
        );
    }
    sizes[rect.size] = result;
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry == null) return;
    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rect.left, rect.top);
    final path = dashed(geometry!);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xAA734C1A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFE5A0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DecorativeRoutePainter old) =>
      old.geometry != geometry || old.rect != rect;
}

class _LandPainter extends CustomPainter {
  _LandPainter(this.geometry, this.rect);
  final JourneyMapGeometry? geometry;
  final Rect rect;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF12617C), Color(0xFF06273F), Color(0xFF0A405D)],
        ).createShader(Offset.zero & size),
    );
    final grid = Paint()
      ..color = const Color(0x1848C3CB)
      ..strokeWidth = .5;
    for (var i = 1; i < 8; i++) {
      canvas.drawLine(
        Offset(size.width * i / 8, 0),
        Offset(size.width * i / 8, size.height),
        grid,
      );
      canvas.drawLine(
        Offset(0, size.height * i / 8),
        Offset(size.width, size.height * i / 8),
        grid,
      );
    }
    if (geometry == null) return;
    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rect.left, rect.top);
    canvas.scale(rect.width, rect.height);
    // The normalized path is prepared once; only the canvas matrix changes.
    canvas.drawPath(
      geometry!.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 / rect.width
        ..color = const Color(0x5534CECF),
    );
    canvas.drawPath(
      geometry!.path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBED39C), Color(0xFF658A69), Color(0xFFD0B981)],
        ).createShader(const Rect.fromLTWH(0, 0, 1, 1)),
    );
    canvas.drawPath(
      geometry!.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7 / rect.width
        ..color = const Color(0xFFE4D5A0),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.geometry != geometry || old.rect != rect;
}

/// Reuse the world vector outside the detailed tile. Longitude wrapping keeps
/// trans-Pacific regions continuous; both layers use the same affine projection.
class _WorldContext extends StatelessWidget {
  const _WorldContext({
    required this.region,
    required this.rect,
    required this.world,
  });
  final JourneyRegion region;
  final Rect rect;
  final bool world;
  @override
  Widget build(BuildContext context) {
    final b = region.bounds;
    final width = world ? rect.width : rect.width * 360 / (b.east - b.west);
    final height = world
        ? rect.height
        : rect.height * 170 / (b.north - b.south);
    final left = world
        ? rect.left - b.centerLongitude / 360 * width
        : rect.left - (b.west + 180) / 360 * width;
    final top = world ? rect.top : rect.top - (85 - b.north) / 170 * height;
    // The full locator and the region use continuous source relief. A small
    // rectangular inset is never pasted over a flat world background.
    return Positioned.fill(
      child: ClipRect(
        child: Stack(
          children: [
            for (final shift in [-1, 0, 1])
              Positioned.fromRect(
                rect: Rect.fromLTWH(left + shift * width, top, width, height),
                child: const _ReliefTile(
                  asset: 'assets/maps/world_relief.webp',
                  decodeWidth: 1024,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapCompass extends StatelessWidget {
  const _MapCompass();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _CompassPainter());
}

class _LocationLeaders extends CustomPainter {
  _LocationLeaders(this.layout, this.selectedId);
  final JourneyMapAnnotations layout;
  final String selectedId;
  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in layout.badges.entries) {
      final point = layout.points[entry.key]!;
      if ((point - entry.value).distance < 1) continue;
      final paint = Paint()
        ..color = const Color(0xE6FFDE90)
        ..strokeWidth = .9;
      canvas.drawLine(
        point,
        entry.value,
        Paint()
          ..color = const Color(0xB300293B)
          ..strokeWidth = 2.3,
      );
      canvas.drawLine(point, entry.value, paint);
      canvas.drawCircle(point, 3, Paint()..color = const Color(0xFF062C40));
      canvas.drawCircle(point, 2, paint);
    }
    for (final entry in layout.labels.entries) {
      final badge = layout.badges[entry.key]!;
      final label = entry.value;
      final end = Offset(
        badge.dx.clamp(label.left, label.right),
        badge.dy.clamp(label.top, label.bottom),
      );
      canvas.drawLine(
        badge,
        end,
        Paint()
          ..color = const Color(0xBBE7BD70)
          ..strokeWidth = .7,
      );
    }
  }

  @override
  bool shouldRepaint(_LocationLeaders old) => old.layout != layout;
}

class JourneyLocationThumbnail extends StatelessWidget {
  const JourneyLocationThumbnail({
    required this.region,
    required this.location,
    required this.tr,
    super.key,
  });
  final JourneyRegion region;
  final JourneyLocation location;
  final bool tr;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label:
        '${location.name.resolve(tr)} · ${tr ? 'Harita kesiti' : 'Geographic inset'}',
    child: RepaintBoundary(
      child: FutureBuilder<JourneyMapGeometry>(
        future: JourneyMapGeometry.load(
          'assets/maps/${region.id}_overview.jgm',
        ),
        builder: (context, snapshot) => CustomPaint(
          painter: _LocationInsetPainter(
            snapshot.data,
            region.bounds,
            location,
          ),
        ),
      ),
    ),
  );
}

Rect _worldFocus(GeoBounds bounds, Rect rect) => Rect.fromLTWH(
  rect.left + (.5 - (bounds.east - bounds.west) / 720) * rect.width,
  rect.top + (85 - bounds.north) / 170 * rect.height,
  (bounds.east - bounds.west) / 360 * rect.width,
  (bounds.north - bounds.south) / 170 * rect.height,
);

class _LocationInsetPainter extends CustomPainter {
  _LocationInsetPainter(this.geometry, this.bounds, this.location);
  final JourneyMapGeometry? geometry;
  final GeoBounds bounds;
  final JourneyLocation location;
  @override
  void paint(Canvas canvas, Size size) {
    final (x, y) = bounds.project(location.latitude, location.longitude);
    const width = 640.0;
    final height = width / bounds.aspectRatio;
    final rect = Rect.fromLTWH(
      size.width / 2 - x * width,
      size.height / 2 - y * height,
      width,
      height,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _LandPainter(geometry, rect).paint(canvas, size);
    canvas.drawCircle(
      size.center(Offset.zero),
      6,
      Paint()..color = HarborSupportColors.deep,
    );
    canvas.drawCircle(
      size.center(Offset.zero),
      4,
      Paint()..color = HarborSupportColors.gold,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LocationInsetPainter old) =>
      old.geometry != geometry ||
      old.bounds != bounds ||
      old.location != location;
}

/// Four recently used raster decode buckets; evict unused previous regions from
/// Flutter's shared image cache instead of retaining every detailed map visited.
/// Feather only the tile boundary into the geographic context. The callbacks
/// are stable and the whole terrain sits inside the existing RepaintBoundary.
class _FeatheredRelief extends StatelessWidget {
  const _FeatheredRelief({required this.asset, required this.decodeWidth});
  final String asset;
  final int decodeWidth;
  static Shader _horizontal(Rect rect) => const LinearGradient(
    colors: [
      Colors.transparent,
      Colors.white,
      Colors.white,
      Colors.transparent,
    ],
    stops: [0, .035, .965, 1],
  ).createShader(rect);
  static Shader _vertical(Rect rect) => const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Colors.white,
      Colors.white,
      Colors.transparent,
    ],
    stops: [0, .035, .965, 1],
  ).createShader(rect);
  @override
  Widget build(BuildContext context) => ShaderMask(
    shaderCallback: _horizontal,
    blendMode: BlendMode.dstIn,
    child: ShaderMask(
      shaderCallback: _vertical,
      blendMode: BlendMode.dstIn,
      child: _ReliefTile(asset: asset, decodeWidth: decodeWidth),
    ),
  );
}

class _ReliefTile extends StatefulWidget {
  const _ReliefTile({required this.asset, required this.decodeWidth});
  final String asset;
  final int decodeWidth;
  @override
  State<_ReliefTile> createState() => _ReliefTileState();
}

class _ReliefTileState extends State<_ReliefTile> {
  static final _recent = <String, ImageProvider>{};
  late ImageProvider _provider;
  void _select() {
    _provider = ResizeImage(
      AssetImage(widget.asset),
      width: widget.decodeWidth,
    );
    final key = '${widget.asset}@${widget.decodeWidth}';
    _recent.remove(key);
    _recent[key] = _provider;
    if (_recent.length > 4)
      _recent.remove(_recent.keys.first)!.evict().ignore();
  }

  @override
  void initState() {
    super.initState();
    _select();
  }

  @override
  void didUpdateWidget(_ReliefTile old) {
    super.didUpdateWidget(old);
    if (old.asset != widget.asset || old.decodeWidth != widget.decodeWidth)
      _select();
  }

  @override
  Widget build(BuildContext context) => Image(
    image: _provider,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.low,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stack) => const SizedBox.shrink(),
  );
}
