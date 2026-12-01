# Sail & Solve

A strategic mobile puzzle game for Android and iOS.

## Technology Stack

- Dart
- Flutter
- Flame
- Blender
- SQLite

## Architecture

- Clean Architecture
- Modular Monorepo
- Deterministic Game Engine
- Offline-First

## Development Status

Phase 1A: UI-01 through UI-05 implemented. Game implementation has not started.

The mobile app includes a first-frame opening, welcome, login, registration,
password reset, guest main menu, and a mode-selection placeholder. Account
operations are explicitly disabled until a real authentication provider is
integrated. Forms validate locally and never store credentials or send email.
Guest sessions are memory-only and end when the app restarts or the player exits.

UI-06 through UI-10 remain pending: editable profiles, settings, full mode
selection, chapter selection, and persistent local storage. Profile and settings
buttons currently explain their availability. The harbor area reserves space for
future F3 artwork; no game scene or game rules have been added.

UI-11 is partially checked with widget tests at 320×568, 390×844 (iPhone 13),
and 412×915, including larger text and keyboard insets. Device testing and an
interactive Chrome review remain pending.

The app keeps Application, Infrastructure, and Presentation separate, with shared
theme/widgets and centralized navigation. No dependencies were added. The current
Flutter SDK's Material compatibility export is retained with import-scoped
deprecation annotations, pending a separate Material package migration.

From `apps/mobile`, run:

```powershell
C:\dev\flutter\bin\flutter.bat run -d chrome
```

Validation from the repository root:

```powershell
C:\dev\flutter\bin\flutter.bat analyze --no-pub
```

Mobile tests from `apps/mobile`:

```powershell
C:\dev\flutter\bin\flutter.bat test --no-pub
```

## License

All rights reserved.
