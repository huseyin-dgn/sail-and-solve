import 'arena_profile.dart';
import 'entity_id.dart';
import 'grid.dart';
import 'physical_access.dart';
import 'physical_arena.dart';
import 'train.dart';
import 'train_yard.dart';

/// Reads the versioned physicalLayout representation already emitted by
/// TrainYard.physicalLayoutData. This is a geometry codec, not a GameState
/// hydration API. Inventory/ownership must come from trusted content or replay.
final class PhysicalLayoutCodec {
  const PhysicalLayoutCodec();

  // External input budgets, independent of gameplay tuning. These are checked
  // before constructing profiles or running pairwise geometry validation.
  static const maximumRegions = 512;
  static const maximumDimension = 100000;
  static const maximumStringLength = 1024;
  static const maximumLayers = 512;

  PhysicalObstructionIndex decode(Object? data) {
    final root = _object(data, const {
      'geometryVersion',
      'policyVersion',
      'profile',
      'placements',
    });
    final policy = _integer(root['policyVersion']);
    if (_integer(root['geometryVersion']) != PhysicalArenaGeometry.version ||
        (policy != PhysicalObstructionIndex.policyVersion &&
            policy != PhysicalObstructionIndex.mysteryPolicyVersion)) {
      throw const FormatException('Unsupported physical layout version');
    }
    final p = _object(root['profile'], const {
      'width',
      'length',
      'layers',
      'difficulty',
      'narrow',
      'covered',
      'regions',
    });
    final width = _positive(p['width'], maximumDimension);
    final length = _positive(p['length'], maximumDimension);
    final layers = _positive(p['layers'], maximumLayers);
    final regions = _boundedList(p['regions'], maximumRegions);
    final placements = _boundedList(
      root['placements'],
      PhysicalArenaGeometry.maximumPlacements,
    );
    try {
      final profile = ArenaProfile(
        size: GridSize(width: width, height: length),
        layerLimit: layers,
        difficultyKey: _string(p['difficulty']),
        narrow: _boolean(p['narrow']),
        allowFullyCoveredCargo: _boolean(p['covered']),
        usableRegions: [for (final raw in regions) _region(raw)],
      );
      final index = PhysicalObstructionIndex(
        PhysicalArenaGeometry(
          profile: profile,
          placements: [
            for (final raw in placements) _placement(raw, layers, policy),
          ],
        ),
      );
      if (index.layoutPolicyVersion != policy) {
        throw const FormatException('Noncanonical physical layout policy');
      }
      return index;
    } on ArgumentError {
      throw const FormatException('Invalid physical layout geometry');
    }
  }

  /// Bind decoded geometry to independently established wagon inventory and
  /// removal receipts. TrainYard revalidates identity, layers and live support.
  /// This does not establish the authenticity of either supplied input.
  TrainYard restoreYard(
    Object? data, {
    required Iterable<Train> trustedTrains,
  }) => TrainYard(trains: trustedTrains, physicalIndex: decode(data));

  static ArenaRegion _region(Object? raw) {
    final v = _tuple(raw, 4);
    return ArenaRegion(
      column: _nonnegative(v[0], maximumDimension),
      row: _nonnegative(v[1], maximumDimension),
      width: _positive(v[2], maximumDimension),
      length: _positive(v[3], maximumDimension),
    );
  }

  static PhysicalCargoPlacement _placement(
    Object? raw,
    int layers,
    int policy,
  ) {
    final mystery =
        policy == PhysicalObstructionIndex.mysteryPolicyVersion &&
        raw is List &&
        raw.length == 9;
    final v = _tuple(raw, mystery ? 9 : 8);
    if (mystery && v[8] != true) {
      throw const FormatException('Invalid mystery marker');
    }
    return PhysicalCargoPlacement(
      cargoId: EntityId(_string(v[0])),
      layer: _nonnegative(v[1], layers - 1),
      isMystery: mystery,
      footprint: PhysicalFootprint(
        origin: PhysicalPoint(_coordinate(v[2]), _coordinate(v[3])),
        longAxis: PhysicalPoint(_coordinate(v[4]), _coordinate(v[5])),
        sideAxis: PhysicalPoint(_coordinate(v[6]), _coordinate(v[7])),
      ),
    );
  }

  static Map _object(Object? value, Set<String> keys) {
    if (value is! Map ||
        value.length != keys.length ||
        !value.keys.every(keys.contains)) {
      throw const FormatException('Unexpected physical layout fields');
    }
    return value;
  }

  static List _boundedList(Object? value, int maximum) {
    if (value is! List || value.length > maximum) {
      throw const FormatException('Invalid physical layout list');
    }
    return value;
  }

  static List _tuple(Object? value, int length) {
    final result = _boundedList(value, length);
    if (result.length != length) {
      throw const FormatException('Invalid physical layout tuple');
    }
    return result;
  }

  static int _integer(Object? value) {
    if (value is! int) throw const FormatException('Expected integer');
    return value;
  }

  static int _nonnegative(Object? value, int maximum) {
    final n = _integer(value);
    if (n < 0 || n > maximum) {
      throw const FormatException('Physical layout integer outside budget');
    }
    return n;
  }

  static int _positive(Object? value, int maximum) {
    final n = _nonnegative(value, maximum);
    if (n == 0) throw const FormatException('Expected positive integer');
    return n;
  }

  static int _coordinate(Object? value) {
    final n = _integer(value);
    if (n < -maximumDimension || n > maximumDimension) {
      throw const FormatException('Physical layout coordinate outside budget');
    }
    return n;
  }

  static String _string(Object? value) {
    if (value is! String ||
        value.isEmpty ||
        value.length > maximumStringLength) {
      throw const FormatException('Invalid physical layout string');
    }
    return value;
  }

  static bool _boolean(Object? value) {
    if (value is! bool) throw const FormatException('Expected boolean');
    return value;
  }
}
