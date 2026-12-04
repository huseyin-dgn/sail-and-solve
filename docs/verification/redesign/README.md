# Verification evidence — 2026-12-04

The adjacent `.log` files are local delivery evidence (the repository's existing log ignore rule still applies). Nothing has been staged or committed.

- `sail-redesign-core-tests.log`: 580 native Core tests.
- `sail-redesign-content-tests.log`: 1 registration test.
- `sail-redesign-tools-tests.log`: 1 CLI integration test with actual subprocesses.
- `sail-redesign-mobile-final.log`: 339 mobile tests, including new live-render contracts and saved Endless results.
- `sail-redesign-core-chrome.log`: 17 Chrome Core tests.
- `sail-redesign-chrome.log`: actual player release-app browser flow and responsive capture review.
- `sail-redesign-fixture-chrome.log`: actual Chrome development-only scenes, all five mechanics and certified/technical capacity fixtures.
- `sail-redesign-analysis.log`, `sail-redesign-apk.log`, `sail-redesign-web-build.log`, `sail-redesign-review-build.log`: analysis and build output.
- `git-diff-check.log`: explicit Git whitespace check return code.

Commands use the existing `C:/dev/flutter` SDK. Pure Dart tests run from their package directories; Flutter commands run from `apps/mobile`, except the final workspace-wide analysis. Chrome uses the installed local Chrome executable. No physical mobile device or FPS profiler was used.

See [handoff](../../FINAL_CORE_AND_GAMEPLAY_DESIGN_HANDOFF.md) for the visual PARTIAL status, preserved baseline, screenshots and reproduction instructions. Passing tests do not establish reference-quality art.
