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
password reset, guest main menu, and separate Journey/Endless preview cards. Account
operations are explicitly disabled until a real authentication provider is
integrated. Forms validate locally and never store credentials or send email.
Guest sessions are memory-only and end when the app restarts or the player exits.

UI-06 through UI-10 remain pending: editable profiles, settings, full mode
selection, chapter selection, and persistent local storage. Profile and settings
buttons currently explain their availability. A decorative Flutter-painted
isometric harbor provides the visual direction for future F3 artwork, without
adding a playable scene or game rules.

The UI redesign adds wave patterns, layered game buttons, themed forms, and a
four-page harbor guide. Open “Limanı keşfet” from welcome or the guest menu to
explore trains, temporary storage, ships, and route planning. Swipe or continue
through the guide, skip it, or return with Back. Completing it returns to its
origin without changing the guest session. The guide is explanatory artwork,
not an interactive tutorial or implementation of the described mechanics.

UI-11 is partially checked with widget tests at 320×568, 390×844 (iPhone 13),
and 412×915, including larger text and keyboard insets. Onboarding additionally
checks reduced motion, swiping, skipping, completion, and guest-session retention.
Rendered widget previews were visually reviewed at 390×844. Device testing and
an interactive Chrome review remain pending.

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
C:\dev\flutter\bin\dart.bat analyze --fatal-infos apps/mobile
```

Mobile tests from `apps/mobile`:

```powershell
C:\dev\flutter\bin\flutter.bat test --no-pub
```

## License

All rights reserved.
