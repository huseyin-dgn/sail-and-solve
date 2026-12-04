export 'package:game_content/recipe.dart' show generationRecipe;
export 'package:game_core/game_core.dart'
    show
        PuzzleSolver,
        SolverBudget,
        SolverResult,
        SolverStatus,
        SolverObjective,
        SolverStrategy,
        ProceduralLevelGenerator,
        GenerationConfiguration,
        GenerationResult,
        GenerationStatus,
        GenerationMechanic,
        GeneratedLevel,
        SolutionCertificate,
        gameStateFingerprint,
        enumerateLegalActions,
        verifySolutionCertificate;

/// Portable versioned recipe. Export also includes the complete materialized
/// state/certificate; reload regenerates and compares rather than trusting it.
