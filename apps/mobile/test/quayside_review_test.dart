import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/generated_arena_level.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/development/transformation_level.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/quayside_layout.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

DenseArenaLevel generated(int count) {
  final result = const ProceduralLevelGenerator().generate(
    GenerationConfiguration(
      seed: 2,
      cargoCount: count,
      layers: count == 30 ? 3 : 4,
      maxAttempts: 1,
      profile: ArenaProfile(
        size: GridSize(width: 620, height: 560),
        layerLimit: 8,
        difficultyKey: 'dense',
        allowFullyCoveredCargo: true,
      ),
      solverBudget: SolverBudget(
        strategy: SolverStrategy.greedy,
        maxExpanded: 2000,
        maxVisited: 10000,
        maxDepth: count * 4 + 10,
        maxBytes: 96000000,
      ),
    ),
  );
  expect(result.status, GenerationStatus.verified, reason: result.detail);
  return verifiedGeneratedArena(result.level!);
}

void main() {
  for (final (name, create, size)
      in <(String, DenseArenaLevel Function(), Size)>[
        (
          'normal',
          () => DenseArenaExamples.build(ArenaExample.medium),
          const Size(393, 852),
        ),
        (
          '30-cargo',
          () => SpatialArenaExamples.build(SpatialArenaExample.normal),
          const Size(1440, 900),
        ),
        (
          '48-narrow',
          () => SpatialArenaExamples.build(SpatialArenaExample.narrow),
          const Size(393, 852),
        ),
        (
          '96-technical',
          () => SpatialArenaExamples.build(SpatialArenaExample.dense),
          const Size(1440, 900),
        ),
        (
          'future-pending',
          FutureMoveDevelopmentLevel.build,
          const Size(393, 852),
        ),
        ('linked', LinkedCargoDevelopmentLevel.build, const Size(1440, 900)),
        (
          'consequence',
          ConsequenceDevelopmentLevel.build,
          const Size(393, 852),
        ),
        ('balance', CargoBalanceDevelopmentLevel.build, const Size(393, 852)),
        (
          'transformation',
          TransformationDevelopmentLevel.build,
          const Size(393, 852),
        ),
        ('generated30-verified', () => generated(30), const Size(1440, 900)),
        ('generated48-verified', () => generated(48), const Size(1440, 900)),
        ('won', SpatialArenaExamples.tactical, const Size(393, 852)),
        ('lost', SpatialArenaExamples.tactical, const Size(393, 852)),
        for (final size in [
          const Size(320, 568),
          const Size(430, 932),
          const Size(768, 1024),
          const Size(1600, 900),
        ])
          (
            'responsive-${size.width.toInt()}',
            () => SpatialArenaExamples.build(SpatialArenaExample.normal),
            size,
          ),
      ]) {
    testWidgets(
      'Quayside live scene $name has bounded controls and correct state',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPadding);
        final level = create();
        final session = HarborSession(
          configuration: level.configuration,
          autoTick: false,
        );
        addTearDown(session.dispose);
        void apply(GameCommandResult? r) {
          expect(r?.isApplied, isTrue);
          session.finishAnimation(session.transition!.serial);
        }

        if (name == 'future-pending') {
          final (cargo, ship) = level.walkthrough.first;
          apply(
            session.move(session.select(cargo)!, CargoDestination.ship(ship)),
          );
          expect(session.state.futureMoves.pending, isNotEmpty);
        }
        if (name == 'won') {
          for (final (cargo, ship) in level.walkthrough) {
            apply(
              session.move(session.select(cargo)!, CargoDestination.ship(ship)),
            );
          }
          expect(session.outcome.kind, GameOutcomeKind.won);
        }
        if (name == 'lost') {
          apply(
            session.move(
              session.select(EntityId('tactical-red-b'))!,
              CargoDestination.ship(EntityId('tactical-red')),
            ),
          );
          expect(session.outcome.kind, GameOutcomeKind.lost);
        }
        final output = Platform.environment['SAIL_REVIEW_DIR'];
        final sdk = Platform.environment['SAIL_FLUTTER_ROOT'];
        if (output != null && sdk != null) {
          await t.runAsync(() async {
            final font = FontLoader('Ahem')
              ..addFont(
                File(
                  '$sdk/engine/src/flutter/txt/third_party/fonts/Roboto-Regular.ttf',
                ).readAsBytes().then(ByteData.sublistView),
              );
            final icons = FontLoader('MaterialIcons')
              ..addFont(
                File(
                  '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                ).readAsBytes().then(ByteData.sublistView),
              );
            await font.load();
            await icons.load();
          });
        }
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.light.copyWith(
              textTheme: AppTheme.light.textTheme.apply(
                fontFamily: 'ReviewRoboto',
              ),
            ),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const ValueKey('review-capture'),
              child: DenseHarborScreen(level: level, session: session),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(DenseArenaCanvas), findsOneWidget);
        expect(find.byKey(const ValueKey('dense-storage')), findsOneWidget);
        for (final dock in session.view.loadingPoints) {
          expect(
            find.byKey(ValueKey('dense-dock-${dock.id.value}')),
            findsOneWidget,
          );
        }
        if (size.width >= 900)
          expect(find.byType(QuaysideLayout), findsOneWidget);
        for (final key in ['dense-pause', 'dense-storage']) {
          final rect = t.getRect(find.byKey(ValueKey(key)));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(size.width));
          expect(rect.bottom, lessThanOrEqualTo(size.height - 16));
        }
        if (output != null) {
          final context = t.element(find.byType(DenseHarborScreen));
          await t.runAsync(() async {
            for (final path in [
              'pro04d_sea',
              'pro04d_coast',
              'pro04_ref_stone',
            ]) {
              await precacheImage(AssetImage('assets/art/$path.webp'), context);
            }
          });
          await t.pumpAndSettle();
          final boundary = t.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('review-capture')),
          );
          await t.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(output).create(recursive: true);
            await File('$output/fixture-$name.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(t.takeException(), isNull);
      },
    );
  }
}
