# GC-32 / GC-33 - Store and monetization

Development delivery, 2026-12-04. The existing personal economy is reused. A server provenance for the **same harbor-credit unit** uses additive PostgreSQL migrations and the existing authenticated Dart API. Live payments and advertising remain disabled. Local fixtures do not establish production provider readiness.

## Twenty-task acceptance matrix

PASS is limited to the stated local evidence. PARTIAL/BLOCKED identify real missing provider/platform capability; they are not deferred security exceptions.

| Task | Status | Implementation, evidence and limits |
|---|---|---|
| GC-32.01 | PASS | `store_policy.dart`: stable product/policy IDs, account/platform/mode eligibility, benefit, price/SKU, localization and caps. Existing Core EconomyService remains the personal transaction engine. Invalid catalog tests fail closed. |
| GC-32.02 | PASS | Separate personal/server provenance, one currency, no conversion/import. Real cloud/API integration proves restoring personal credits cannot recreate server money or rights. |
| GC-32.03 | PASS | Migrations 010-014: locked zero-default account, immutable ledger/catalog versions, exact operation/provider identities, frozen intents and durable entitlements. Concurrent spend, insufficient funds, rollback, overflow and actual dropped HTTP acknowledgement tests. |
| GC-32.04 | PASS | Existing verified Auth/live session, subject-bound strict API bodies, bounded history, narrow RPCs and default-deny RLS. A/B, anon, unauthenticated and direct mutation tests. |
| GC-32.05 | PASS | Actual existing hint; free rights retained. Server debit creates an entitlement; exact owner/run/action/revision/fingerprint consumption precedes local adoption. Real Core + API/cloud integration and Chrome proof. Personal unranked save tampering is not prevented or called verified gameplay. |
| GC-32.06 | PASS | Durable pending operations/prepared journal before network, status/retry, controller gate and owner/session fencing. Ack loss, failed local writes, app reconstruction and explicit recovery tested. |
| GC-32.07 | PASS | Relational/indexed receipts outside cloud JSON; no identity eviction; pre-checkout capacity guard; measured sample below. Existing 256/4096 fail-closed limits retained. Commercial lifetime retention/capacity remains a release blocker. |
| GC-32.08 | PASS | Minimal Profile/normal Endless links, existing widgets, TR/EN catalog prices, sources, confirmation, history, retry, unavailable/insufficient states, consumption/recovery and actual hint suggestion. Widget/Chrome evidence. |
| GC-32.09 | PASS | Stable SKU plus immutable `(id,policy)` rows. Intent freezes price/benefit; known pending intent retries via status without re-pricing. No remote admin/config service. |
| GC-32.10 | PASS | Real local HTTP/Postgres, Core help, RLS, conflict/duplicate/ack loss/cap/policy/overflow tests, cloud isolation and actual earned-credit Chrome store flow. |
| GC-33.01 | PARTIAL | Real google_mobile_ads 9.2.0 and in_app_purchase 3.3.1 adapters/build integration; unsupported/Web unavailable. Runtime rejects fixture enabling; test roots/routes excluded from Docker entrypoint. Physical native/StoreKit and live integration unavailable. |
| GC-33.02 | PARTIAL | Opt-in/consent/ranked guard, single presentation, timeout/disposal and owner fencing; mode-aware pause/resume boundary; SDK reward only signals pending. Local lifecycle tests pass; runtime ad UI and physical playback remain unavailable. |
| GC-33.03 | PARTIAL | Official Android debug test App ID, no automatic ad initialization, development-only test mode/release guard; UMP form/canRequestAds/privacy options adapter. No real consent/ad request; audience/region/privacy decisions and native validation remain open. |
| GC-33.04 | PARTIAL | Original raw query SHA-256/ECDSA DER verification using vetted libraries, fixed Google key source/cache, key/nonce/time/metadata checks. Signed fixture + real HTTP callback/DB pass. Actual Google delivery/public HTTPS/runtime registration blocked. |
| GC-33.05 | PASS | Local signed-proof one-time ledger grant, nonce-derived owner, duplicate/cooldown/expiry/cap guards and bounded status refresh. No client-only or personal-wallet ad grant. Local test-ledger acceptance only. |
| GC-33.06 | PARTIAL | Native SKU query/localized ProductDetails, pending/cancel/error/restore stream, disposal, account/intent gates, Android hash/iOS UUID binding and no auto-consume. Durable-before-finish/retry/stale owner tests. Real catalog/account association/startup reconciliation disabled. |
| GC-33.07 | PARTIAL | Official productsv2 adapter validates package path, SKU/state/account/quantity/environment; grant before consume, exact retry. Real HTTP fixture + DB exercise pending/canceled/wrong evidence, ack loss, cross-account duplicate and reversal. Live credentials, encrypted durable token reconciliation and license testing are blockers. |
| GC-33.08 | BLOCKED | Explicit AppleVerificationUnavailable, no decode-and-grant or substitute trust root. Vetted Apple chain/JWS validation, credentials, native association and macOS/iOS sandbox absent. Apple products disabled. |
| GC-33.09 | PARTIAL | Consumable restore never regrants; exact reversal or nonnegative restricted review; canceled intents cannot resurrect. Notification verification/reverification boundary exists, live webhooks/refunds closed. Financial deletion preserves receipts and requires review; automated anonymization/legal retention/support operations not implemented. |
| GC-33.10 | PARTIAL | Local tests/builds/Chrome/integrity recorded separately. Device, real provider, sandbox and hosted readiness not established; live sale/ad controls unavailable. |

## Catalog and trust domains

Policy `store-development/1`; currency `harbor-credit`. Prices, quantities, commercial frequency and presentation name are development policy, not production decisions.

| Product | Benefit/source | Eligibility |
|---|---|---|
| paid-hint | Existing Core hint, personal price 5, maximum 3 purchases/run | Normal Endless; existing free hints preserved |
| verified-hint | Server price 5 -> one account-bound hint right | Verified permanent account; explicit online use in personal Endless |
| dev-credit-pack / dev.harbor.credit25 | Test consumable, 25 server credits; no real-money price | Native contract/HTTP fixture; runtime checkout disabled |
| dev-rewarded-credit / development-rewarded | Test reward, 5 server credits | Signed isolated fixture only; runtime ads disabled |
| unsupported-helpers | Future existing helper presentation slot | Disabled; no invented help rule |

Personal XP/wallet/stars/receipts/daily/cloud are untrusted online. No summation, exchange, import, cloud restore or offline receipt credits the server. Both balances are shown by source. Ranked stays the existing 12-cargo, no-help/no-reward replay policy.

Server rights are never copied into the personal reward-right inventory. Only an explicitly authorized, already consumed hint effect is persisted in the personal journal. Cloning an unranked personal save can clone personal state; it cannot create a second server consumption, authoritative credit or verified score. No absolute offline anti-cheat claim is made.

## Atomicity and recovery

New server balance is zero. No runtime test-credit endpoint exists. Every money route uses verified permanent Supabase subject/live session, strict body keys and narrowly granted service RPCs. Owner/amount supplied by clients are rejected. RLS denies direct table access. Service keys never enter Flutter.

Account row locks serialize credit/debit/refund. Integer balance is constrained to 0..1e12. Catalog version rows cannot be edited/deleted; intents freeze price and benefit. Purchase commits debit, immutable receipt and entitlement together. Exact retry returns the prior result after a real dropped HTTP acknowledgement; conflicting identities roll back. Capacity is reserved before checkout and existing reserved fulfillment remains possible at the cap.

Before consumption the valid client requires explicit account/profile binding and a saved private cloud baseline, so the original profile can be restored after switching accounts. Pending prepared hints block profile reset/erasure, foreign rebinding and another account's consumption on the same run. This is recoverability, not conversion of private money into verified funds.

Hint consumption reuses the existing Harbor economy gate and journal transaction: validate normal Endless lease -> fork real Core journal -> prepare legal purchased UseAssistance -> persist bounded owner pending snapshot and exact operation/run/version/fingerprint -> server unique consume -> local atomic journal write/adoption. Free hints and the personal wallet are preserved. The fingerprint binds the consumption target; it is not server gameplay attestation. Invalid/terminal/over-limit help cannot consume a right.

Pending operation/prepared snapshot survives timeout, failed local save and reconstruction. Explicit recovery confirms restoring that exact personal run, checks the durable server receipt, validates the real journal, backs up the previous copy, preserves wallet/XP/preferences and invalidates the previous Endless lease. No replacement entitlement is issued. Controller gates serialize save/pause/purchase; old owner/session callbacks cannot apply to another profile. Retry/status are user-triggered, not periodic polling.

States distinguish intent/pending/verified/committed/applied/finalized and canceled/rejected/retry/reversed/review. Uncertain network failure is retryable. Definitively verified cancellation is terminal; cancellation racing a committed grant preserves it in restricted review. No paid receipt is silently discarded.

## Providers and production blockers

The app does not initialize ads, request tracking or start a payment on launch. Native payment/rewarded buttons are unavailable. There are no banner/interstitial/app-open/forced ads, subscriptions, external checkout, analytics or new premium currency.

AdMob native adapter: explicit consent update/form, canRequestAds and privacy options; one ad, timeout/disposal and owner fencing. Test mode accepts only the official platform test unit in development and is rejected in release. SDK onUserEarnedReward only signals pending; authority is server proof. RewardedFlow persists intent, uses mode-aware pause/resume callbacks and bounded status refresh. Runtime ad intent/callback routes are not registered; authenticated fixture intent and signed callback routes exist only in server tests. No actual ad or consent request was made. [Rewarded guide](https://developers.google.com/admob/flutter/rewarded), [test configuration](https://developers.google.com/admob/flutter/test-ads), [UMP/privacy](https://developers.google.com/admob/flutter/privacy).

SSV preserves the exact signed query prefix/order/encoding. It rejects duplicate/unknown fields, bad DER/signature/key/unit/reward/time and invalid nonce. Custom data is opaque UUID, without email/secret; owner/policy come from stored nonce. Verification uses basic_utils/PointyCastle SHA-256/ECDSA, not custom cryptography. Fixed `https://www.gstatic.com/admob/reward/verifier-keys.json`, bounded 16-key/64KiB response, one-hour cache and single-flight refresh; unknown keys do not cause per-request fetch amplification. Fixture roots cannot be substituted into the Google verifier. Real Google HTTPS delivery is not established. [Official SSV](https://developers.google.com/admob/flutter/ssv).

Play uses a trusted server credential supplier and fixed official API; there is no client-provided URL/credential. productsv2 checks configured package, SKU, PURCHASED/PENDING/CANCELLED state, obfuscated owner hash, test environment, quantity, refundability and consumption. Global token hash deduplicates across accounts; order ID/client success is not proof. Durable grant precedes consume; ack failure retries the same identity. A consumed token without a matching prior receipt is rejected. Native autoConsume is false; completion follows durable verification, with duplicate/owner fencing. Google requires acknowledgement within three days after a purchase becomes purchased. No real consume/refund/payment call was made. [Security](https://developer.android.com/google/play/billing/security), [integration/deadline](https://developer.android.com/google/play/billing/integrate), [one-time lifecycle](https://developer.android.com/google/play/billing/lifecycle/one-time), [productsv2](https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.productsv2).

Apple: installed StoreKit2 adapter forwards applicationUserName to appAccountToken; UUID shape is enforced, real association is unproven. No trusted Apple chain/JWS verifier is installed. Decode alone, client root certificates and fake production adapters never grant. Apple remains disabled. [App Store Server API](https://developer.apple.com/documentation/appstoreserverapi), [Notifications V2](https://developer.apple.com/documentation/appstoreservernotifications), [StoreKit](https://developer.apple.com/documentation/storekit), [Flutter IAP](https://docs.flutter.dev/resources/in-app-purchases-overview).

Before live release: provider consoles/SKUs/package identity and credentials; encrypted durable provider-token storage/restart reconciliation and ack deadlines; vetted Apple verifier; physical consent/lifecycle/background tests; authenticated RTDN OIDC/audience and Apple notification signatures plus transaction reverification; public HTTPS/SSV registration; refund/support/monitoring; privacy/audience/regional disclosures; legal retention/anonymization; lifetime fulfillment capacity. Native wrappers and local fixtures do not satisfy these blockers. No runtime flag automatically enables them.

## Refund, deletion and bounded storage

Untrusted webhook JSON cannot invoke reversal. Live webhook/refund routes are closed until provider authentication plus transaction reverification are ready. Local proof tests exercise grant/finalize/reversal, duplicate delivery and no resurrection. Sufficient balance reverses exactly once; spent funds leave nonnegative balance and restricted manual review. New operations cannot bypass restriction. Offline progression is untouched. No real refund call occurs.

Self-only deletion is extended by PostgreSQL trigger/API check: financial intents/receipts produce 409 financial_retention_review. Paid/pending rights and provider identities survive. Nonfinancial deletion still works. Automated financial closure/anonymization and a legal retention schedule are **not implemented** and block release. Financial test users/records are deliberately retained as bounded isolated evidence; immutable receipts are not disabled to clean them.

Existing cloud 256 exact operations, 2MiB/three revisions and personal 4096 claim/receipt caps remain fail-closed. New relational ledger is excluded from cloud JSON. No economic/provider identity is TTL-evicted or approximated with Bloom filters. Development intents: 64/owner and 1000 global; worst-case outstanding fulfillment also checks a 9000 receipt reserve. Safe archive/tombstone closure, privacy retention and support capacity are concrete GC-34 requirements; that task was not started. Real money must stay off until commercial lifetime capacity is adequate.

Economy budget: 120 global/20 owner requests per minute under common API 180/60 limits. History: 20/page, bounded offset. API: eight in-flight, 262144 JSON bytes, depth 12/nodes 20000/string 65536. Provider response: 64KiB/eight-second timeout; consent 15 seconds, ad 45 seconds. Test reward policy: three intents per server UTC day and one-minute cooldown. No personal DailyClock authority, Redis, worker, cron, polling or keep-alive.

Measured sample (`db-size.txt`): 66 accounts, 288 intents averaging 248 bytes, 87 ledger rows averaging 336 bytes, 39 entitlements averaging 137 bytes, 40 provider identities averaging 143 bytes. Six tables with indexes occupied 581632 bytes. These sparse test pages are not a capacity benchmark. Real compacted private snapshot: 29681 bytes, excluding server ledger/pending metadata. Illustrative 100MiB app budget at 1MiB/active owner permits only about 100 owners before other costs; real workload and receipt caps dominate. Supabase Free is limited (currently 500MB database), not unlimited or guaranteed capacity. [Plan reference](https://supabase.com/pricing).

## Verification, setup and workspace

Exact commands/counts/readiness are in [verification](verification/gc32-gc33/README.md) and [server README](../apps/game_server/README.md). Final results: **1047 native + 63 Chrome = 1110 Dart tests**, including **399 mobile**, plus **26 SQL assertions**. Actual Chrome purchase/consumption and Docker restart passed. Analysis, Android/Web/Docker builds and 45/45 graphics hashes passed. Native/Chrome counts exclude reruns; SQL/app flows are separate. Mobile full suite uses concurrency 2; heavy package compilers and Docker/Flutter builds are sequential. Content/level_tools and their transitive behavior were unchanged, so their historical suites were not rerun. Core economy/help/reward and browser regressions were run.

Existing project/network/loopback ports are retained: sail-solve-gc29 / sail-solve-gc29-loopback; DB 54322, Supabase 54321, Mailpit 54324, native API 8088, Docker API 8089, Web 8767. Migrations 010-014 are additive; no reset/link/db-push/deployment. Other projects' containers/networks/volumes were not modified.

Necessary dependencies only: google_mobile_ads 9.2.0, in_app_purchase 3.3.1, basic_utils 5.8.2, PointyCastle 4 and transitive dependencies. SDK/unrelated dependencies were not upgraded. Docker copies production lib/bin/Core/contracts, excluding fixture routes/roots. AOT startup rejects MONETIZATION_FIXTURES=true. No service/provider/private fixture secret is in Flutter.

Initial develop HEAD: 1617a291063022675ad2428cc3b5b17be413cb17. Git/index and 45 Quayside hashes were captured first; final integrity compares them and preserves existing user changes. No Core/gameplay/render/theme/art/map/audio redesign, commit/push/stash/reset/clean or remote deployment. GC-34/35/36/37-39/final design were not started.

Source inventory: `verification/gc32-gc33/task-files.txt`; Dart formatting inventory alongside it. Changes cover store contracts, additive financial migrations/RLS, economy/provider API and fixtures, AppSession/Endless transaction integration, controllers/native wrappers, minimal localized store/profile/pause/account entry points, manifests, dependency lock, local tools and delivery docs.
