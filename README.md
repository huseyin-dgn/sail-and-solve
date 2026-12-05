# Sail & Solve

A strategic mobile puzzle game for Android and iOS.

## Current development status (`develop`)

Sail & Solve now has a playable deterministic Dart game engine, Journey and
Endless, progression, daily missions, content, audio, local Auth/cloud backup,
ranked replay and a development-only store/authoritative economy. The Flutter
app also has a Web development target. Real payments and advertising remain off.
The project is a local beta, not a released production service.

Current sources and status:

- `apps/mobile`: Flutter application and game presentation.
- `packages/game_core`: pure Dart rules, generation, solver and progression.
- `packages/game_content`, `packages/level_tools`: versioned content and tooling.
- `packages/backend_contracts`, `apps/game_server`: shared contracts and Dart API.
- `supabase`: local Auth, PostgreSQL, migrations and RLS tests.
- [Development roadmap](docs/DEVELOPMENT_ROADMAP.md).
- [Store and monetization delivery](docs/GC32_GC33_STORE_MONETIZATION.md).
- [GC-33-FIX completion and local verification](docs/GC33_FIX_COMPLETION.md).

The current completion report distinguishes local beta PASS from remaining
production software, provider and physical-device blockers. Live monetization
remains disabled.

## Technology Stack

- Dart
- Flutter
- Flame
- Blender
- Supabase Auth / PostgreSQL / Dart HTTP API
- SharedPreferences-based local application storage

## Architecture

- Clean Architecture
- Modular Monorepo
- Deterministic Game Engine
- Offline-First

## Historical Phase 1C notes (superseded by the current roadmap above)

Phase 1C: UI-01–UI-10, UI-12–UI-14, UI-16 and UI-17 implemented at the
application/UI level. UI-11/UI-15 have widget-based compatibility and accessibility
checks; native-device and interactive Chrome QA remain pending.
Game implementation has not started.

The mobile app includes a first-frame opening, welcome, login, registration,
password reset, guest main menu, Journey/Endless selection and detail screens,
chapter selection, help and about screens. Journey leads to an empty chapter list;
Endless explains its availability. Actual game launch stays disabled. Reusable
chapter cards accept future display metadata; no sample chapters are shipped.
Account
operations are explicitly disabled until a real authentication provider is
integrated. Forms validate locally and never store credentials or send email.
Guest sessions, local player identity, name, avatar, preferences and onboarding
completion survive app restarts. Logging out preserves the profile and settings;
continuing as a guest reuses that profile.

Profiles support validated names and eight nautical icon avatars. Settings
store music/effects toggles and volumes, vibration, reduced motion and a language
preference. Reduced motion is applied throughout the UI and combined with the
system accessibility preference. Audio and haptic engines are not connected.
All application UI, validation, dialogs, accessibility labels and help text support
Turkish and English through Flutter's ARB/gen-l10n infrastructure. Language changes
apply immediately and persist. A fresh install follows a supported device language,
falling back to English. Existing explicit language preferences are preserved;
the new Device language option restores automatic selection. Player-entered names
and the Sail & Solve, Journey and Endless names are not translated.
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
The same guide is also available from Settings and Help; it is not duplicated.

UI-11 is partially checked with widget tests at 320×568, 390×844 (iPhone 13),
and 412×915, including larger text and keyboard insets. Onboarding additionally
checks reduced motion, swiping, skipping, completion, and guest-session retention.
Phase 1B adds UI-11/UI-15 checks for profile, avatars, account, settings, reset
dialogs and mode headings at 320×568 with 150% and 200% text scales.
Rendered widget previews were visually reviewed at 390×844. Device testing and
an interactive Chrome review remain pending.
Phase 1C adds Turkish/English checks for mode navigation, chapter empty states,
help/guide/about navigation, live and persisted language switching, unsupported
device locales, translated validation errors and long text with SafeArea insets
at 320×568/200% and 390×844/150%.

The app keeps Application, Infrastructure, and Presentation separate, with shared
theme/widgets and centralized navigation. Direct additions are
`shared_preferences: ^2.5.6` and SDK-provided `flutter_localizations` (which brings
the SDK-pinned `intl` dependency). Existing package/SDK versions are unchanged. The current
Flutter SDK's Material compatibility export is retained with import-scoped
deprecation annotations, pending a separate Material package migration.
The l10n generator's compatibility delegates use the same narrowly documented
deprecation exception through the header in `apps/mobile/l10n.yaml`.

Translations live in `apps/mobile/lib/l10n/app_en.arb` and `app_tr.arb`.
Regenerate the checked-in localization classes from `apps/mobile` using
`C:\dev\flutter\bin\flutter.bat gen-l10n`. Application validation returns typed
issues, which Presentation translates; Application has no localization dependency.

Android, iOS and web display Sail & Solve with an original temporary geometric
sailboat icon. This icon is a placeholder, not the final professional logo.
It can be regenerated with `python apps/mobile/tool/generate_temporary_icon.py`
(Pillow is a developer-tool requirement only). App/bundle identifiers are unchanged.
Version `0.1.0+1` is centralized in `application/app_info.dart` and checked against
`pubspec.yaml` in tests; update them together when changing the project version.
The About screen displays that version and Flutter's open-source license viewer.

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

Gameplay engine and spatial-arena handoff: [PRO-04B](docs/PRO04B_GAMEPLAY_ENGINE.md).

## License

All rights reserved.
