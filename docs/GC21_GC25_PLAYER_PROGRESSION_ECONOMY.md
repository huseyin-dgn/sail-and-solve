# GC-21–GC-25 — Player progression and economy

Development acceptance: 2026-12-04. GC-21 **PASS**, GC-22 **PASS**, GC-23 **PASS**, GC-24 **PASS**, GC-25 **PASS**, within the explicit local limits below. These are technical systems and development fixtures; production balance and final graphics are not decided here. GC-26 has not started.

## Authority and transaction boundary

`packages/game_core/lib/src/progression/` contains Flutter-independent, immutable `PlayerProgression`, `XpCurve`, `XpView`, `XpAward`, achievement definitions/catalog/progress/views, `PlayerWallet`/`CurrencyReceipt`, reward definitions/bundles/claims, score policies and frozen Endless results. `PlayerProgressionEngine` computes an entire staged aggregate; widgets never supply authoritative XP, stars, score or currency.

Journey settlement accepts the actual authorized `JourneyAttempt`, its real terminal `GameState` and previous `JourneyProgress`. Stars come from `attempt.finish`, not an input flag. Endless settlement reads an actual terminal journal and rejects provider/technical failures. Game selection, invalid commands, pause, save, resume, restart and abandonment do not award XP. Genuine losses retain outcome/statistics without a first-completion reward.

`AppSession` integrates the pure engine with the existing serialized `LocalAppStore` write boundary. One root JSON write contains Journey progress plus its player settlement, or the Endless journal plus its settlement. State, result summaries and listeners publish after a successful write. Failure leaves the prior published aggregate unchanged and permits retry with the same identity. This is application-level snapshot consistency, not a claim of filesystem fsync or server anti-cheat guarantees.

`LocalAppData.playerProfiles` belongs to the existing root schema 1, keyed by the same owner as Journey/Endless. Owner epochs and Journey/Endless session generations reject stale callbacks. Reset/change of owner preserves former owners' saved maps. Immutable model caching avoids repeatedly decoding the entire receipt history during UI rebuilds.

## XP and rewards: development policy only

Policy `player-development/1` uses curve `development-xp/1`: 50 listed levels, first step 30 XP and step growth 20 XP. Threshold for level n is `30*(n-1) + 10*(n-1)*(n-2)`. Level is derived from total XP. At the last listed level the default keeps accumulating safe XP; optional `capAtMaximum` stops additional XP at the last threshold without reducing already earned XP after migration. Explicit threshold tables and increasing curves reject unsafe or non-increasing entries. Awards expose before/after totals, policy/source identity, old/new levels and every reached level.

| Source | Development award | Eligibility |
| --- | --- | --- |
| Journey first completion | 40 XP, 30 credits | Once per campaign/level/content version |
| New best star threshold | 10 XP, 5 credits | Once per newly earned threshold, including first clear |
| Port | 25 XP, 20 credits | All existing required port levels verified, available and completed |
| Player level | 10 credits | Each newly reached lifetime level once |
| Achievement | 5 XP, 5 credits | Each stable achievement once; first achievement manually claimed |
| Endless terminal | 2 XP per completed obligation; 5 credits per wave | Per-run caps 1,000 XP / 100 credits |
| Replay | Disabled | Optional configured source with bounded replay slots (maximum 10) |

No existing Journey unlock/star rules are replaced. First/star identity follows the campaign's existing exact content-version completion behavior. Port eligibility uses the existing campaign definitions; unavailable or unverified content prevents completion. No new campaign is authored.

`RewardBundle` can contain XP, this currency, helper rights and bounded references. `PlayerReward` freezes the eligible bundle, source, policy version, mode and claimed state, so a later catalog edit does not silently alter a pending reward. Eligibility and claiming are distinct. Automatic and manual claims share one atomic draft. Profile/source/semantic source IDs make first clears, star thresholds, ports, levels and achievements unique. An Endless result uses its origin run ID, preserved across save/resume and compaction. Duplicate results and claims are no-ops.

Level/achievement/reward chains run to a fixed point with an explicit operation budget (development 512). Achievement dependency cycles are rejected before use; exhausting a chain budget rejects the complete draft, never a partially paid chain. Claimed helper rights redeem through the same service ledger without a currency debit. No automatic real money or premium currency exists.

## Achievement facts and catalog

The development catalog has 13 entries: first level, first three-star level, first port, 12 completed obligations, three departed ships, two waves in one Endless result, one successful Future Move, Consequence, Linked Cargo, balanced ship departure, Cargo Transformation, an unassisted win, and player level two. Titles/descriptions use TR/EN localization keys. The unassisted entry is hidden until unlocked and depends on first completion. Hidden views redact title, description, target and progress.

Typed categories include all five mechanics, Journey, stars, ports, cargo, ships, Endless, unassisted and player level. Cumulative counters and single-result maxima are separate; two one-wave runs cannot satisfy a two-wave single-run target. Unlocks persist a monotonic event sequence and never re-emit on reload. Unlocking and reward claiming remain separate states.

`playerSessionMetrics` reads real outcomes, Endless statistics and domain runtime counters. Physical cargo is distinct from completed root obligations: split/merge lineage does not fabricate extra obligations. Default cargo achievement and score use obligations. Rewindable `settledMechanics` derive from existing successful domain events (Future completion, linked/consequence processing, actual transformations, balanced departure and storage arrivals). Undo/checkpoint restore rewind these facts. Existing lifetime mechanic/helper/Undo/checkpoint ledgers remain spent; no parallel event bus was added. Merely selecting cargo or leaving Future Move incomplete gives no successful-mechanic fact.

## Currency and a real paid hint

There is one currency, `harbor-credit`, with initial development balance zero. Wallets retain owner, balance, gross earned/spent, policy version and bounded receipts. Credit/debit validate before mutation; insufficient funds, negative values, overflow and conflicting duplicate identities fail. Repeating the same payload is idempotent. Reversal requires an earlier, reversible original, opposite direction, matching amount and one reversal only. Consumed paid services are non-reversible. JSON validates receipt continuity, arithmetic and totals.

`EconomyService` represents price, enabled state, allowed modes, helper kind and per-run purchase limit. Existing helper kinds provide future service contracts; the live coordinator intentionally enables only a real Endless hint. Development price is 5 credits, maximum three purchases per run. The existing three free hints remain available; purchased hints are counted separately. No extra storage, Undo, move, time or terminal recovery grant is invented outside motor support.

Purchase sequence: validate owner/session and central policy; acquire Harbor economy gate and journal transaction token; fork journal; apply real purchased `UseAssistance` through the motor; stage entitlement redemption or wallet debit; write the wallet and resulting journal in one root snapshot; adopt the fork and publish only after write success. The actual hint must exist and be currently legal. A hint is a legal suggestion, not a guarantee of solving the full level.

While purchase is pending, live gameplay/ticks/restart and direct journal execution/compaction are blocked. Pause is deferred until release; save/pause-and-save waits for the in-flight purchase. A stale pre-purchase snapshot therefore cannot overwrite the grant. Double-clicks reject or deduplicate; locked direct saves fail explicitly. Failed persistence publishes neither the debit nor the hint. Crash/reload sees the prior snapshot or the complete debit+hint snapshot. Tests read both sides of the gated write, retry failures, switch owners, and reject terminal/unfunded/disabled/over-limit purchases. Undo/checkpoints cannot refund spent rights or money.

## Endless score, records and history

Development score is `10*completedObligations + 25*departedShips + 100*completedWaves`. Physical cargo has zero default weight; both units can be explicitly weighted in another policy. Typed weights/penalties cover moves, active domain milliseconds, assistance, Undo, checkpoints, storage and each mechanic. Optional stage percent multiplies positive points before configured penalties; result clamps at zero. No mandatory helper penalty or wall-clock bonus is imposed.

`EndlessPlayerResult` freezes origin ID, owner, configuration/content/provider versions, seed, score policy/version, facts, score and genuine loss/player-end reason. Only termination settles the run. Saving, pausing, resuming, reloading and compaction do not reward it again.

Independent personal records track score, waves, ships, obligations, stage and active time. Comparison keys include configuration/content/provider and score policy versions. Different policies do not overwrite each other's records; ties retain the first committed record. Recent results are newest first, bounded to 20 in development (configurable maximum 100). Bounded best results sort within compatible cohorts by score then stable ID. `bestFor(key)` also includes that cohort's persistent score record even if global history pruning removed its run. Personal records retain frozen results independently of recent/best lists. There is no online leaderboard.

## Persistence, migration and limits

Missing `playerProfiles` initializes zero XP/currency and no fabricated achievements. Existing Journey records, stars and Endless saves survive. Legacy Endless snapshots lacking the `playerProgression` eligibility marker remain ineligible for retrospective rewards/records throughout that run; a newly started run is eligible. Old schema-2 checkpoints without settled-mechanic sidecars retain unknown historical facts as zero. Schema-1 command replay can reconstruct actual successful facts. Optional paid-hint command/canonical fields are omitted at zero/false, preserving prior certificates/default signatures.

Policy identity/version plus a canonical exact configuration signature guard silent edits of curve, catalog, rewards, service, score and limits. Signature is cached and bounded to 128,000 characters. An incompatible configuration requires explicit `migratePlayerPolicy(previousPolicy)` using the known old policy. Migration preserves totals, claims and historical records, derives the new level, and does not retroactively grant old level rewards. Current-policy scores are recalculated from saved facts during validation; old cohorts retain their frozen versioned results.

All progression arithmetic validates integers in `[0, 1,000,000,000,000]` before addition/multiplication on VM and web. No bit-shift sentinel, NaN or infinity is used. Technical bounds: 4,096 curve entries; 512 achievement definitions; 4,096 wallet receipts, processed result/service IDs and reward claims; 32 service definitions and 32 record cohorts; maximum 100 recent/best results; IDs up to 512 characters; reward-reference fanout 16; configurable chain limit up to 4,096 (development 512). These are explicit development storage limits. Reaching a receipt/cohort bound rejects a new transaction while preserving saved data; IDs are never silently evicted to permit duplicate rewards. Long-term safe ledger summarization is a future production decision.

## Presentation contracts and files

Read-only APIs: `AppSession.playerProgression`, `playerXp`, `ProgressionPolicy.catalog`, `AchievementView`, `PlayerSettlement` (XP award, currency delta, reached levels, unlocks, previous/new records and pending rewards), `recentFor`, `bestFor`, and per-kind `records`. Actions: `claimPlayerReward`, `purchaseEndlessService`, existing controller save/retry/terminal flows and explicit policy migration. Journey/Endless controllers expose settlement only after successful save.

Existing Profile gets a functional progression card with expandable achievements, manual claims and records. Existing results show saved XP/currency/level/score/PB summaries. Existing help popup gets paid-hint confirmation, price and retry/failure feedback. New strings are localized in TR/EN. These are functional connections using current components; final presentation/animation can consume the same models later. Real release Chrome verified a genuine Journey win (95 XP), a paid hint (90→85 credits, all free hints retained), one terminal Endless record and reload without duplicate settlement or JavaScript errors.

Task source files: seven files in `packages/game_core/lib/src/progression/`, export in `game_core.dart`; paid-hint/runtime/settled-fact/transaction support in `game_engine.dart`, `assistance_engine.dart`, `endless_engine.dart`, `session_snapshot.dart`, `endless_archive.dart`, `state_checkpoint.dart`, `solver_engine.dart`, and `endless_development.dart`. Application changes: `app_session.dart`, `local_app_data.dart`, `harbor_session.dart`, Journey/Endless controllers. UI: `player_progression_widgets.dart`, profile/Journey/Endless screens and the minimal help-popup addition in `dense_harbor_screen.dart`; ARBs/generated localizations. Tests: six new Core progression suites, two mobile progression suites, existing compaction assertions; `tools/progression_chrome_smoke.py` and this report/roadmap/evidence.

The working tree was already extensively dirty, including the user's Quayside HD patch and previous Core work. Baseline tracked/index patches and HD hashes were captured outside the repo in `C:\dev\gc21-gc25-baseline`. Graphics/render files and assets from those earlier changes are not claimed as this task's work. No dependencies or SDK changed by this task. No staging, commit, reset, stash, checkout, push or remote workflow was performed.

## Verification and subtask matrix

Evidence is in [verification/gc21-gc25](verification/gc21-gc25/README.md). Full suites: **603 Core** (23 new), **353 mobile** (11 new; initial HD patch accounts for three tests beyond the older 339 report), **1 Content**, **1 Level Tools** = **958 native PASS**. Real Chrome Core: **40 PASS** (17 prior +23 new), total **998 test executions PASS**; targeted mobile 11 rerun after final Core changes. Analysis clean. Android debug APK and web release built. Release-app Chrome flow and integrity checks are recorded separately in that evidence index.

| Subtask | Status | Concrete evidence |
| --- | --- | --- |
| GC-21.01 | PASS | Per-owner aggregate; derived XP view |
| GC-21.02 | PASS | Explicit/increasing curves, optional cap, rejected invalid thresholds |
| GC-21.03 | PASS | Versioned source rewards; capped terminal Endless XP; bounded replay |
| GC-21.04 | PASS | Immutable XP award metadata and atomic draft |
| GC-21.05 | PASS | Multiple reached levels, unique milestones, no reload regrant |
| GC-21.06 | PASS | Actual Journey result/stars; first/replay/improvement/loss distinctions |
| GC-21.07 | PASS | Authentic terminal journal; stable origin settlement ID |
| GC-21.08 | PASS | Owner maps, legacy initialization, explicit migration, write retry |
| GC-21.09 | PASS | Existing profile/result components consume saved views |
| GC-21.10 | PASS | XP/rewards/safety suites and mobile integration, Chrome |
| GC-22.01 | PASS | Typed versioned definitions, localization/reward/dependency keys |
| GC-22.02 | PASS | All categories; 13 development entries |
| GC-22.03 | PASS | Persisted progress, unlock sequence and distinct claim state |
| GC-22.04 | PASS | Actual events/outcomes, rewindable facts, root obligations |
| GC-22.05 | PASS | Cumulative and single-result evaluation separated |
| GC-22.06 | PASS | Hidden view redaction and DAG validation |
| GC-22.07 | PASS | One unlock; automatic/manual reward and finite chain |
| GC-22.08 | PASS | Per-owner save/reload and existing profile card |
| GC-22.09 | PASS | Achievement/safety/real eight-level campaign integration |
| GC-23.01 | PASS | One currency; zero initial development balance |
| GC-23.02 | PASS | Owner wallet, gross totals, balance, receipts and policy |
| GC-23.03 | PASS | Credit/debit/idempotency/reversal validation |
| GC-23.04 | PASS | Central real reward sources, no UI credit authority |
| GC-23.05 | PASS | Configurable service contract; paid hint enabled only |
| GC-23.06 | PASS | Actual motor hint and debit in one persisted snapshot |
| GC-23.07 | PASS | Free rights/checkpoints/recovery retained; terminal rejection |
| GC-23.08 | PASS | Locks, duplicate protection, stale owner rejection and retry |
| GC-23.09 | PASS | Version plus exact signature; explicit migration |
| GC-23.10 | PASS | Wallet display and confirmed help-popup purchase |
| GC-23.11 | PASS | Wallet/Core/mobile gated-write/crash/failed-save tests |
| GC-24.01 | PASS | Central bundles, definitions, frozen eligible claims |
| GC-24.02 | PASS | Journey, Endless, port, achievement and level sources |
| GC-24.03 | PASS | Profile/source/semantic identity and motor eligibility |
| GC-24.04 | PASS | First clear and newly earned star threshold receipts |
| GC-24.05 | PASS | Real verified required levels in existing port |
| GC-24.06 | PASS | Automatic/manual claims, retry and duplicate no-op |
| GC-24.07 | PASS | Bounded fixed point; atomic rejection on exhaustion |
| GC-24.08 | PASS | Saved-only controller summaries and profile claims |
| GC-24.09 | PASS | Rewards/safety/mobile failed-save and profile tests |
| GC-25.01 | PASS | Deterministic typed metric weights, versioned score |
| GC-25.02 | PASS | Checked arithmetic, nonnegative score, fact recomputation |
| GC-25.03 | PASS | Optional stage multiplier/helper/storage/mechanic effects |
| GC-25.04 | PASS | Frozen authentic result, seed/version/end reason/facts |
| GC-25.05 | PASS | Six independent compatible personal records; stable ties |
| GC-25.06 | PASS | Bounded recent/best, cohort filters and retained PB |
| GC-25.07 | PASS | Stable run ID; save/resume/compaction and duplicate tests |
| GC-25.08 | PASS | Existing Endless result summary and profile records |
| GC-25.09 | PASS | Safety/integration/Chrome including policy-cohort pruning |

## Remaining production decisions and technical limits

Production XP curve/maximum behavior, reward sizes, replay incentives, catalog size/targets, actual prices/services/limits, helper penalties, score multipliers, migration rollouts and long-term ledger summarization remain open. Development fixtures are not production balancing. Existing platform storage provides no server authenticity or cloud synchronization. No physical Android-device, battery/endurance or store-release verification was performed; the debug APK is a build artifact. Task files pass formatting; a read-only broad formatting probe reports 24 pre-existing files outside this task, preserved without rewriting. No online leaderboard, ads, IAP, premium currency, backend, daily tasks or final graphic design was added.
