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

Phase 1B: UI-01–UI-07, UI-10, UI-14 and UI-16 implemented.
Game implementation has not started. UI-08/UI-09 gameplay destinations remain pending.

The mobile app includes a first-frame opening, welcome, login, registration,
password reset, guest main menu, and separate Journey/Endless preview cards. Account
operations are explicitly disabled until a real authentication provider is
integrated. Forms validate locally and never store credentials or send email.
Guest sessions, local player identity, name, avatar, preferences and onboarding
completion survive app restarts. Logging out preserves the profile and settings;
continuing as a guest reuses that profile.

Profiles support validated names and eight nautical icon avatars. Settings
store music/effects toggles and volumes, vibration, reduced motion and a language
preference. Reduced motion is applied throughout the UI and combined with the
system accessibility preference. Audio and haptic engines are not connected.
The language preference is saved, but full Turkish/English translation is pending.
Account management provides profile editing, existing unavailable account forms
and confirmed logout. A decorative Flutter-painted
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
Phase 1B adds UI-11/UI-15 checks for profile, avatars, account, settings, reset
dialogs and mode headings at 320×568 with 150% and 200% text scales.
Rendered widget previews were visually reviewed at 390×844. Device testing and
an interactive Chrome review remain pending.

The app keeps Application, Infrastructure, and Presentation separate, with shared
theme/widgets and centralized navigation. `shared_preferences: ^2.5.6` is the
only added direct dependency. The current
Flutter SDK's Material compatibility export is retained with import-scoped
deprecation annotations, pending a separate Material package migration.

Local storage is accessed only through the Infrastructure adapter using
`SharedPreferencesAsync`. Application owns the immutable, versioned JSON data
and serializes writes before updating UI state. Its only owned key is
`sail_and_solve.app.v1`; clearing data removes just that key, never all platform
preferences. This is independent of future game saves and stores no passwords,
tokens, account credentials or progression. Malformed/missing fields use safe
defaults; storage access failures offer retry or show a save error.

Settings reset affects preferences only. Profile reset generates a new local
identity/name/avatar while preserving settings, onboarding and the guest session.
Clearing all local app data removes the profile, preferences, guest session and
onboarding status and returns to welcome. Every reset and logout asks for
confirmation; cancel leaves stored data unchanged.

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
