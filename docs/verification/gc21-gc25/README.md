# GC-21–GC-25 verification — 2026-12-04

| Check | Result | Evidence |
| --- | --- | --- |
| Full Core suite | 603 PASS; 23 new | [core-final.log](core-final.log) |
| Full mobile suite | 353 PASS; 11 new | [mobile-final.log](mobile-final.log) |
| Game Content | 1 PASS | [content-final.log](content-final.log) |
| Level Tools real CLI | 1 PASS | [tools-final.log](tools-final.log) |
| Native total | 958 PASS | Four full suites above |
| Real Chrome Core | 40 PASS | [chrome-core.log](chrome-core.log) |
| Native + Chrome | 998 test executions PASS | Excludes duplicate targeted reruns |
| Latest affected mobile integration/widgets | 11 PASS | [final-focused.log](final-focused.log) |
| Static analysis | No issues | [analysis.log](analysis.log) |
| Formatting of task files | 38 files, zero changes needed | [format-scoped.log](format-scoped.log) |
| Android debug | Built APK | [apk.log](apk.log) |
| Web release | Built, native process exit 0 | [web.log](web.log) |
| Real release app in installed Chrome | PASS | [chrome-app.log](chrome-app.log) |
| HD assets/index/branch/HEAD/whitespace | PASS | [integrity.json](integrity.json) |

Chrome app proof uses real UI commands and a fresh guest: first authored Journey level completed, 95 XP and 90 credits saved; paid hint confirmed, wallet 85, paidHints 1, free hints spent 0; actual Endless end saved exactly one result; page reload preserved XP/wallet/result identities, with no JavaScript page errors. It does not inject gameplay or mutate browser storage. It creates no screenshots.

Commands (Flutter SDK `C:\dev\flutter`, no dependency changes):

```powershell
# In packages/game_core
dart test
dart test --platform chrome test/player_xp_test.dart test/player_achievements_test.dart test/player_economy_test.dart test/player_rewards_test.dart test/player_progression_safety_test.dart test/player_paid_assistance_test.dart test/limit_model_test.dart test/solver_test.dart test/endless_compaction_test.dart
# In packages/game_content and packages/level_tools respectively
dart test
# In apps/mobile
flutter test
flutter test test/player_progression_integration_test.dart test/player_progression_widget_test.dart
flutter build apk --debug
flutter build web --release
# Repository root
dart analyze
python -m http.server 8765 --bind 127.0.0.1 --directory apps/mobile/build/web
python tools/progression_chrome_smoke.py
```

Build artifacts: `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` and `apps/mobile/build/web/`. No physical-device or store-release test is claimed. Web compilation's successful Wasm dry-run advisory is informational; the actual Flutter subprocess returned zero. Logs are normalized to UTF-8. `.log` artifacts remain local under the repository's existing ignore rules.

Core compaction tests also compare player metrics before/after restore for all five mechanics and run 20,100 actual clock commands, 157 compactions, bounded archive 13,268 bytes in the reported fixture. This is a bounded technical test, not an unbounded lifetime or device endurance guarantee.

Git stayed on `develop`, HEAD `7dfe7e7a60ee55a8209bf5d61a27be8836d4ca82`, staged diff empty before and after. All 45 captured Quayside HD asset hashes match. `git diff --check` exits zero; existing Windows line-ending advisories are recorded separately from whitespace errors. No commit/push/remote workflow occurred.

The additional repository-wide formatting probe used `--output=none` and reported formatting differences in 24 existing files outside this task (including existing UI/art sources). Those files were not rewritten. See [format-existing.log](format-existing.log); the task-scoped formatting check passes. The broad formatting result is not represented as a repository-wide PASS.
