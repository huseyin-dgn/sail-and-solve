# GP04 — Compiled content and runtime validation

The existing 24 Journey entries, campaign ID/version, recipes, order, star rules,
and all Endless save identities stay unchanged. This patch does not change the
puzzle rules, certificate format, or presentation art.

## Build step (from apps/mobile)

Run `dart run tool/compile_physical_campaign.dart` with the project's Dart SDK.
The offline compiler independently certifies the 24 existing recipes, reconstructs
all their initial fingerprints, then writes the generated Dart source. Commit
that generated source along with this patch. Run the same tool with `--check`
to detect stale build output. The empty source is deliberately a development
fallback; it is not a production artifact.

At runtime the compiled source is parsed, reconstructed, and checked against its
exact initial fingerprints. No constructive solver runs for the compiled Journey
catalog. This metadata is trusted local build output, not a format for accepting
external user-supplied levels. CI must compare it to fresh offline certification.
The four foundation identities, progress version and 20 extension entries remain
unchanged. A build with a nonempty compiled manifest defaults to the physical
candidate profile; `--dart-define=PHYSICAL_PRODUCTION_CANDIDATE=false` selects
legacy content, including its old progress and assistance policy. Endless resume
still routes by saved provider identity. No automatic progress migration from
legacy development content is attempted. The content status remains development
pending product acceptance.

Runtime certificate verification now returns the verified terminal state
internally; the advanced validator checks the exact action whitelist and three
transformation records during that replay rather than executing the entire
witness a second time. All fingerprint, cost, outcome and authored batch checks
remain mandatory. This does not remove live merged-board proof or promise
frame-time performance. Four most recently used visual layouts are retained.

## Acceptance

- Offline compiler output is reproducible, all 24 configurations match fresh
  certificate fingerprints, malformed manifest/recipe rejected.
- Candidate default after compilation, explicit legacy build still usable.
- Core targeted advanced/solver tests on VM and Chrome; legacy Flutter widget
  tests run with explicit false after compilation. New compiled catalog tests
  run without overrides. Report actual cold catalog time, not offline compile
  time as gameplay latency.
- Remaining: broader physical arena geometry and vessel flow, independent
  advanced mechanic combinations, real device performance, and final redesign.
