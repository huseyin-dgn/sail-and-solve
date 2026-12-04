# Sail & Solve — Test stratejisi

## Final Core update (2026-12-03)

Current evidence: 580 Core, 321 mobile, one Game Content and one Level Tools test pass; 17 real Chrome Core tests plus release web application smoke. Exact-limit legacy migration and 20,100 accelerated commands verify checkpoint behavior.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Added 26 Core and 19 mobile tests for actual multiwave commands, replay, owner isolation, helpers and real Journey stars/migration. Full suites, analysis, responsive checks and Android debug build are recorded in the handoff.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Journey campaign verification (2026-12-03)

Current technical acceptance: **validation in progress**. Production content count,
final difficulty/economy and cloud/live-session saves are outside this acceptance.

| Check | Evidence |
| --- | --- |
| Core | PASS: 492 retained + 28 new = **520**; full `dart test` |
| Mobile | Final full suite pending; 219 retained + 31 new = **250** expected |
| Focused Journey | PASS: 28 Core and 31 mobile tests |
| Analysis | PASS: `dart analyze packages/game_core apps/mobile`, no issues |
| Other packages | N/A: game_content and level_tools contain only .gitkeep, no Dart package or moved campaign logic |
| Format / whitespace | Final check pending |
| Android debug APK | Build pending |
| Responsive | Widget coverage: five requested sizes ? English/Turkish, scale 1.5, SafeArea, reduced motion; visual capture review pending |
| Physical device | Not performed; no physical device or device-performance claim |

Full Core log: packages/game_core/core-gc15-test.log. Full mobile log:
apps/mobile/mobile-gc15-test.log. Focused logs: journey-core-test.log and
journey-focused-test.log in the respective packages. APK log: apps/mobile/apk-gc15-build.log.
All are ignored local artifacts. APK: apps/mobile/build/app/outputs/flutter-apk/app-debug.apk.
Captures: apps/mobile/build/gc15, with optional existing SDK fonts for readable QA;
no fonts/assets/dependencies were added to the application.

| GC-15 subtask | Status and evidence |
| --- | --- |
| .01 Existing infrastructure | PASS ? central engine/session/store/approved screens reused; baseline fixtures retained |
| .02 Campaign model | PASS ? immutable ports/groups/levels, stable IDs/order/version/start/status |
| .03 Catalog | PASS ? factories, previous/next/port lookup; one cached level, no retained live sessions |
| .04 Configuration | PASS ? existing GameConfiguration and exact mechanic flags, three global docks |
| .05 Validation | PASS ? duplicate/reference/order/cycle/start/configuration/version/unverified/unavailable errors tested |
| .06 Progress | PASS ? result records derive completion, unlock and winning best results |
| .07 Unlock/ports | PASS ? first open, sequential real wins, loss stays locked, port crossing/final completion |
| .08 Lifecycle | PASS ? authorized start, pause/resume, restart/new ID, exit and stale-session isolation |
| .09 Winning | PASS ? actual manifests/root obligations; mismatched/nonterminal state cannot produce result |
| .10 Move limit | PASS ? central move accounting, last permitted move win and existing recovery rules retained |
| .11 Time | PASS ? injected clock, opt-in timed/unlimited, inclusive deadline, pause/animation policies, expiry |
| .12 Loss/recovery | PASS ? actual timeout/move outcomes, safe recovery queries; no fabricated win |
| .13 Undo/checkpoint | PASS ? spent time retained, old capabilities rejected after restart, existing mechanic barriers retained |
| .14 Results | PASS ? terminal attempt/session/configuration proof, moves/time/goals/mechanic stats |
| .15 Replay/best | PASS ? completed levels replay, loss does not erase best, current-version best only |
| .16 Local persistence | PASS ? actual-command terminal writes/reopen, additive legacy app schema |
| .17 Safety/idempotency | PASS ? serialized writes, duplicate no-write, fail/reopen/retry, corrupt/future read protection |
| .18 Compatibility | PASS ? exact level versions, stable-ID reorder, removed results retained; future versions blocked |
| .19 Map | PASS ? existing art uses real port completion/access; development banner, no redesign |
| .20 Selection | PASS ? real open/locked/completed cards, names, best moves, start callbacks |
| .21 Play navigation | PASS ? locked direct routes fail; actual fixture/session launched; previews cannot save |
| .22 HUD | PASS ? level, actual moves/root progress, timer and mechanic-specific existing panels |
| .23 Pause/exit | PASS ? pause/resume/settings/restart and confirm exit; no unfinished-session save |
| .24 Win panel | PASS ? real outcome, result/save state, retry, unlocked next and final campaign completion |
| .25 Loss panel | PASS ? actual reason, retry-save/restart/return; no next unlock |
| .26 Five mechanics | PASS ? existing independent profiles plus all-five final real manifest win |
| .27 Development campaign | PASS ? eight levels/two ports, explicitly development and separate from production counts |
| .28 Solvability | PASS ? every authored campaign walkthrough uses actual central commands and terminal wins |
| .29 Core/campaign tests | PASS ? 28 new; full Core 520; no extra activated package |
| .30 Persistence tests | PASS ? controlled TestStore only; real wins, reopening, best, owner epochs, errors/schema/retry |
| .31 Mobile tests | PENDING ? 31 new focused pass; full suite finalization |
| .32 Responsive/accessibility | PENDING ? five sizes/two languages passed focused; final readable capture review |
| .33 Architecture/performance | PASS ? immutable metadata, one active session, no per-frame catalog/disk or second engine |
| .34 Final technical checks | PENDING ? full suite/APK/format/diff finalization |
| .35 Documentation | PASS ? ten requested documents updated; open production policy and physical-device limits explicit |

Proof locations: packages/game_core/test/journey_test.dart,
apps/mobile/test/journey_progress_test.dart and journey_widget_test.dart.
The persistence campaign proof solves **all eight levels** through real commands,
asserts each terminal win/feature profile, persists it, recreates AppSession and
checks unlock/completion, root metrics and final campaign status. It does not use
mock terminal states. The UI scenario enters from the real main menu, drags cargo,
finishes the first level with real commands, saves, selects Next, wins the second
and verifies two records. Responsive cases exercise map/level cards/HUD/pause/win,
next availability, fresh restart and actual controlled-clock loss. Exit-confirmation
and failed-save/retry paths are separately covered. Existing PRO-01/02, dense,
GC-10?14 and all-five transformation solution regressions remain in the full suites.

Safety boundary: local JSON is not a tamper-proof or crash-durability protocol.
Failed writes leave prior published data intact; retry state lives only in memory
and exiting can discard it with a warning. Production timing, changed-content
credit migrations, stars/economy, content volume and cloud identity/merge remain
open. GC-16 has not been started.

## GC-14 - Transformation verification

Verified 2026-12-03: **GC-14 technical acceptance PASS**.

| Check | Result |
| --- | --- |
| Full Core suite (`dart test -r expanded`, packages/game_core) | PASS: 492, including 56 new transformation tests |
| Full mobile suite (`flutter test --no-pub -r expanded`, apps/mobile) | PASS: 219, including 20 new transformation tests |
| Final presentation/localization checks | PASS: 20 focused tests; strengthened independent/all-five solution assertions also PASS |
| Core/mobile `dart analyze --fatal-infos` | PASS: no issues |
| Dart format and git diff whitespace | PASS |
| Android `flutter build apk --debug --no-pub` | PASS: build/app/outputs/flutter-apk/app-debug.apk |
| Responsive QA | PASS: 320x568, 393x852, 430x932, 768x1024, 1440x900; English/Turkish, text scale 1.5, reduced motion |
| Physical device | Not tested; no device performance claim |

Logs are ignored local artifacts: packages/game_core/core-gc14-test.log,
apps/mobile/mobile-gc14-test.log, transformation-mobile-test.log,
transformation-solution-test.log, transformation-render-test.log and apk-gc14-build.log.
Captures are under apps/mobile/build/gc14; existing SDK fonts are optional QA inputs,
not new application assets or dependencies. SDK and dependency versions are unchanged.

| GC-14 task | Status / evidence |
| --- | --- |
| .01 Infrastructure | PASS: fixed-ID checks extended only for validated transformation state |
| .02 Recipe model | PASS: typed immutable ordered conditions and full output definitions |
| .03 Recipe validation | PASS: arity, identity, costs, capacities, group contracts and matcher satisfiability |
| .04 Station | PASS: explicit capacity-unit processing/output bay and station rights |
| .05 Lineage | PASS: immutable historical DAG/root indexes and all-live-descendant obligations |
| .06 Identity/inventory | PASS: fresh version/sequence IDs, strict owner proof and stale-command rejection |
| .07 Merge | PASS: multiple accessible inputs consumed only on full commit |
| .08 Split | PASS: every output prevalidated and required for root completion |
| .09 Convert | PASS: new identity, explicit properties and current matching |
| .10 Atomicity | PASS: late injected failure preserves original snapshot and emits no commit events |
| .11 Locations | PASS: explicit wagon/depot/point/bay sources; ship/direct-ship-output routes closed |
| .12 Dense arena blockers | PASS: existing removal/DAG rules; surviving blockers remain effective |
| .13 Rights/cycles | PASS: positive costs, finite station rights and no refund/minting through cycles |
| .14 Matching | PASS: shared CargoMatchingEngine for inputs and output ship admission |
| .15 Future Move | PASS: locks/cancellation, reservation safety and deterministic post-transform deadlines |
| .16 Linked Cargo | PASS: complete wagon-group merge; historical retirement/undo; partial/group transport bans |
| .17 Consequence | PASS: allowed/denied/shared station access and no cross-area ingredient/output teleport |
| .18 Balance | PASS: unchanged off-ship balance, fresh weights/regions on normal output loading |
| .19 Undo/checkpoint | PASS: exact owner/lineage snapshots, explicit non-refund policy and existing barriers |
| .20 Legal moves | PASS: executable bounded choices; incomplete search never proves deadlock |
| .21 Outcome | PASS: complete initial obligations, partial split safety, real manifests and one terminal event |
| .22 Queries | PASS: immutable public recipes/costs/preview/validity/missing inputs without hidden conditions |
| .23 Mobile station | PASS: minimal controls and bounded visible real output bay using existing sprites |
| .24 Drag/selection | PASS: read-only multi-selection, cancel, stale revalidation and fresh output hit testing |
| .25 Animation | PASS: committed Merge/Split/Convert sprites, reduced motion and restart safety |
| .26 Development level | PASS: 24 roots, required recipes and real-command win |
| .27 Combined profiles | PASS: A-E Core fixtures plus F all-five actual win and explicit feature assertions |
| .28 Responsive/accessibility | PASS: five sizes, two languages, large text, icon/text and reduced motion |
| .29 Core tests | PASS: 436 retained plus 56 new = 492 |
| .30 Mobile tests | PASS: 199 retained plus 20 new = 219 |
| .31 Solvability | PASS: PRO-01/02, GC-10/11/12/13 and both new GC-14 proofs |
| .32 Performance/architecture | PASS: immutable indexes, iterative bounded checks, gesture cache; no general solver/frame lineage work |
| .33 Final checks | PASS: format, analysis, suites, solutions, responsive, APK and diff |
| .34 Documentation | PASS: ten requested design/rule/architecture/format/decision/test/prototype files updated |

Acceptance keeps production recipes/economy/placement and alternative source,
output/delay/group/refund policies unresolved. Unsupported paths are explicitly
closed; GC-15 was unstarted at that milestone; current evidence is recorded above.


New Core coverage is split across transformation_test.dart,
transformation_validation_test.dart and transformation_integration_test.dart.
Tests exercise recipe arity/catalog/capacity/policy validation, immutable and cyclic/
orphan/duplicate lineage rejection, deterministic IDs, multi-stage and finite-cycle
transformations, split partial shipping and remaining-branch conversion, atomic late
failure injection, blocker safety, finite rights, stale commands, undo/checkpoint,
whole-group consumption/rewind, Future locks/deadlines/cancellation, shared station
area access, explicit depot/holding inputs, matching/balance and actual manifest wins.

transformation_mobile_test.dart exercises both authored real-command solutions,
disabled station absence, recipe/ingredient selection, read-only cancellation,
preview, all animation types, output hit testing and ship drag, stale drops/dialogs,
restart during animation, reduced motion, root-based progress, and five screen sizes
in English/Turkish at 1.5 text scale. Screenshots go to ignored build/gc14. Optional
PROTOTYPE_FONT_DIR uses existing SDK fonts for human-readable QA captures.

The existing full suites retain PRO-01/02, GC-10/11/12/13 and PRO-03 regressions.
No previous capacities, level difficulty, matching rules or solutions are weakened.
Physical-device performance is not established by unit/widget tests or APK builds.

## GC-13B.2 - Integration verification

Verified 2026-12-03: **GC-13 technical acceptance PASS** (GC-13A + B.1 + B.2).

| Check | Result |
| --- | --- |
| Core full suite, from packages/game_core: `dart test -r expanded` | PASS: 436 (404 retained + 32 new) |
| Mobile full suite, from apps/mobile: `flutter test --no-pub -r expanded` | PASS: 199 (178 retained + 21 new) |
| `dart analyze --fatal-infos packages/game_core apps/mobile` | PASS: no issues |
| Dart format and git diff whitespace checks | PASS |
| `flutter build apk --debug --no-pub` | PASS: build/app/outputs/flutter-apk/app-debug.apk |
| Five responsive sizes, English/Turkish, optional local SDK fonts | PASS: widget layout and inspected PNG captures |
| Physical device/performance | Not tested; APK and widget results do not establish device performance |

Local validation used the existing C:/dev/flutter SDK without upgrades, dependency
changes, paid services, new artwork, push, or CI. Logs are ignored local files:
packages/game_core/core-test.log, apps/mobile/mobile-test.log, balance-mobile-test.log,
apk-build.log. Optional human-readable capture fonts use PROTOTYPE_FONT_DIR pointing
to the existing SDK bin/cache/artifacts/material_fonts directory.

| GC-13B.2 task | Status and evidence |
| --- | --- |
| .01 Infrastructure review | PASS: reused central models, validation, ledger and flow |
| .02 Consequence | PASS: A/B, shared fleet, direct/holding and depots |
| .03 Transfer points | PASS: atomic ownership, no premature actual region/weight |
| .04 Ship to depot | PASS: explicit vacancy policy and atomic independent retrieval |
| .05 Vacant regions | PASS: retain survivors, fresh sequence on reload |
| .06 Depot to ship | PASS: LIFO, matching, weight/capacity and reservation checks |
| .07 Future Move | PASS: cross-area reservations, retrieval, cancel and completion |
| .08 Linked Cargo | PASS: 2/3 members, same/different ships, atomic area rejection |
| .09 Departure/FIFO | PASS: full/unbalanced hold, balanced departure, clean replacement |
| .10 Undo/checkpoint | PASS: exact snapshots, monotonic rights and existing barriers |
| .11 Legal moves/outcome | PASS: recovery preserved, actual manifest win, configured loss |
| .12 Player queries | PASS: compact actual/projected/validated preview summaries |
| .13 Mobile indicators | PASS: weights, axes, optional detail and disabled-level absence |
| .14 Drag/drop | PASS: legal highlighting/forecast, invalid and stale drop protection |
| .15 Animation | PASS: hull/deck together, bounded tilt, fixed hit target, reduced motion |
| .16 Playable level | PASS: 24 cargo, deterministic win and order-dependent recovery |
| .17 Combined profiles | PASS: B.1 B/C fixtures retained; A/D/E extended, E real win |
| .18 Responsive/accessibility | PASS: five sizes, both languages, symbols/text and reduced motion |
| .19 Core tests | PASS: 436 total |
| .20 Mobile tests | PASS: 199 total, including existing artwork regressions |
| .21 Solvability regressions | PASS: PRO-01/02, GC-10/11/12, GC-13 and combined solutions |
| .22 Architecture/performance scope | PASS: bounded 2/3-member evaluation, cached gesture previews; no solver/frame Core work |
| .23 Final technical checks | PASS: format, analysis, tests, responsive rendering, APK and diff |
| .24 Documentation | PASS: ten requested design/architecture/format/decision/test/prototype documents updated |

Acceptance excludes unresolved production policies and deliberately closed group
storage/retrieval/cross-area and delayed direct area-transfer routes. GC-14 has
no implementation in this change and is not started.


`packages/game_core/test/cargo_balance_final_test.dart` adds 32 tests to the 404
Core regressions. Coverage includes both areas, global shared ledger, direct and
holding routes, shared/separate LIFO depots, atomic rejection, rights, original
region removal, fresh reload positions, reservation stability, cancellation,
completion, public forecasts, two/three-member groups and area rollback,
undo/checkpoint snapshots, departure/FIFO, and recovery instead of premature loss.
Three obsolete GC-13A limitation assertions now check the explicit vacancy-policy
requirement and permitted Consequence construction.

`apps/mobile/test/cargo_balance_mobile_test.dart` adds 21 tests: both real-command
24-cargo wins, wrong-order/full-ship recovery, configured loss without recovery,
read-only and stale drag handling, group preview/retrieval ban, disabled controls,
five viewport sizes in English/Turkish, pause/resume, hull/deck tilt, reduced motion,
invalid then valid gestures, actual depot retrieval/FIFO animations, and pending group forecast-to-actual transitions. The existing full mobile suite retains PRO-01,
PRO-02 easy/medium/hard, GC-10, GC-11 variants, GC-12 solutions and PRO-03 artwork
regressions. Profiles A/D/E are directly exercised here; B/C retain and extend the
GC-13B.1 reservation/group integration fixtures.

Responsive captures are generated under ignored `apps/mobile/build/gc13/` for
320x568, 393x852, 430x932, 768x1024, and 1440x900. These are emulator/widget
renderings, not physical-device performance measurements. No device test is claimed.

## GC-12 — Linked Cargo ve atomik grup transferi

Doğrulama: 36 yeni Core testiyle Core toplamı 349; 10 yeni mobil test ile çalıştırılan etkilenen mobil matris 98 testtir (88 regresyon + 10 GC-12). Toplam 447 farklı test geçti. Commit için ayrıştırılmış snapshot ayrıca statik analiz ve 8 GC-12 mobil etkileşim/çözüm testinden geçti; bu tekrarlar toplama eklenmez. Format ve analiz temizdir.

GC-12 Core testleri geçersiz tanım, 2/3 üye, dış/iç engeller, tekil bypass, tam dağılım, ortak kapasite/ağırlık, geç ret rollback, FIFO/çoklu ayrılma, kaynak/sürüm doğrulama, Future kilit/rezervasyon/iptal/tamamlanma, Consequence erişimi, undo/checkpoint ve terminal sonuçlarını kapsar. Grup seçeneklerinin okunması durumu değiştirmez.

Mobil testler gerçek komutlarla normal ve Consequence 24-yük kazanım kanıtını, grup seçimi/iptal, kısmi/geçersiz/eski drop, ortak saat ve atomik uçuşları kontrol eder. 320×568 (%200 metin), 393×852, 768×1024 ve 852×393 ekranları kapsanır. Mevcut PRO-01/02, GC-10/11 çözüm kanıtları ve etkilenen etkileşim testleri korunur. Görsel çıktılar geçici dizine yazılır; yeni grafik asset üretilmez.

## GC-11 — Doğrulama kapsamı

consequence_test: alan/nokta/train/depo referansları, kaynak üyeliği, global gemi
sınırı/erişimi/FIFO, yön retleri, gerçek tek sahiplik ve sınırsız bekletme, açık
çıkarma sıraları, doğrudan gemi hedefi, ortak/ayrı LIFO/kapasite, depo/gemi geri
hakları, çoklu engel, dört maliyet birleşimi, limit, global rezervasyonlar, Future
Move kaynak alanı/kilidi/iptali, undo/checkpoint ve terminal envanter bütünlüğü.
Salt okunur oyuncu seçimleri güncel alan ve aktarım seçenekleriyle doğrulanır.

consequence_mobile_test: tek yön/ortak/Future Move, çift yön/ayrı ve doğrudan
geçiş varyantlarının 24 yükle gerçek komut çözümü; 320×568/200%, 393×852,
768×1024, 852×393 boyutlarında geçersiz bırakma ardından geçerli alan sürükleme,
alan odağı, transfer yükünden gemiye Future Move ve bekleme. Eski alan bileti
odağı değişince geçersizdir. Mevcut PRO-01/02, GC-10, sürükleme, oturum ve
PRO-03 animasyon testleri ilgili regresyon kapsamındadır. Tüm Core testleri
çalıştırılır; fiziksel cihaz, benchmark ve release derlemesi bu doğrulama değildir.

GC-11 sonucu: 35 yeni Core ve 11 yeni mobil test. Tüm 313 Core testi ve 88 ilgili
mobil test geçti. Telefon/tablet sprite önizlemeleri incelendi; format ve statik
analiz temiz. Kullanıcının PRO-03/tasarım dosyaları commit kapsamına alınmaz.

## GC-10 — Doğrulama kapsamı

Core future_move_test: yapılandırma, erişim/kaynak/matching reddi, normal ve
gecikmeli birlikteliği, kilit/çift rezervasyon/sınır, kapasite/ağırlık/hedef aşımı,
D=1 ve T+1+D, normal turla tamamlanma, çoklu engelleyici, eşit vade/sıra, FIFO,
tek sonuç olayı, ara turlu bekleme/limit/son hakta kazanma, iptal hak/maliyet,
atomik hata/rezervasyon temizliği, undo/checkpoint ve eski komut güvenliği,
deterministik olay/manifest ve cargo kimliği bütünlüğü. Tüm Core regresyonları çalıştırılır.
Ters oluşturma sırasındaki farklı nokta tamamlanmaları ve normal/gecikmeli
aynı-tur dolumları mevcut nokta ID/FIFO sırasını korur.

Mobil future_move_mobile_test: gerçek komutlarla 24 yük çözümü, iptal, farklı
gecikmeler, rezervasyon reddi, normal tur/bekleme tamamlanması. 320×568/200%,
393×852, 768×1024, 852×393'te sürükleme kilidi, bekleme, iptal ve geliştirme seçimi.
Dense arena/layout/session/drag controller, PRO-01 tam çözümü ve PRO-03 gemi
animasyonları ilgili regresyon kapsamıdır. İlgisiz benchmark/release derlemesi
yoktur; fiziksel cihaz testi yapılmış sayılmaz.

GC-10 sonucu: 33 yeni Core ve 7 yeni mobil test. Tüm 278 Core testi ve 77 ilgili
mobil test geçti; statik analiz ve değiştirilen Dart dosyalarının formatı temiz.
GC-10 stage içeriği PRO-03 değişikliklerinden ayrı kopyada da doğrulandı.

## PRO-02 — Çoklu bloker ve drag-drop doğrulaması

9 yeni Core testiyle toplam 245 Core testi PASS: kısmi açılma, bütün blokerlerin
kaldırılması, paylaşımlı/dallanan zincir, bir hamlede çoklu açılma, undo/hamle
sorgusu, ikinci dalda döngü, diamond DAG, öz/yinelenen/eksik/vagon dışı referans,
değişmezlik ve 1800 düğümlü iteratif doğrulama. Uzun benchmark çalıştırılmadı.
Eski çoklu-bloker reddi beklentisi yeni küme kabulüyle güncellendi.

46 yeni mobil test ve mevcut V6/PRO-01 regresyonlarıyla toplam 144 mobil test
PASS: üç örneğin gerçek Core çözümü, layout doğrulaması, yönelim/bounds/örtüşme,
clip hit testing, gerçek jestler, geçerli/geçersiz drop, iptal, eski hedef,
eşzamanlı giriş, depo onayı/LIFO/retrieval, ayrılma/FIFO, undo ve terminal sonuç.
12 hamlelik basit bölüm sürükleyerek de uçtan uca tamamlanır. PRO-01'in 33 hamle
komut ve widget çözümü klasik ekran seçeneğinde hâlâ doğrulanır.

320×568, 360×800, 393×852, 430×932, tablet ve yatay ekran; TR/EN, SafeArea,
büyük yazı, küçük ekranda pause paneli, azaltılmış animasyon ve kamera kontrolleri
kapsanır. Üç Flutter render'ı incelendi. Kullanıcının V6 mod düğmesi tipini
varsayan eski test gerçek Endless başlatma yasağını denetleyecek biçimde güncellendi;
üretim UI'sı test uğruna değiştirilmedi.

dart analyze --fatal-infos temiz. Web debug servisinin derlemesi ve HTTP 200
doğrulandı; gerçek Chrome oynanışı, gerçek cihaz veya cihaz performansı
doğrulanmış sayılmaz. Widget test fontları tarayıcı tipografisinin yerine geçmez.

## PRO-01 — Mobil prototip doğrulaması

Mevcut 60 mobil teste 33 test eklendi; toplam 93 test PASS. Dokuz oturum testi,
16 oynanış/widget testi ve sekiz responsive/klavye/render testi vardır.
Deterministik bölüm gerçek Core komutlarıyla ve widget'lara dokunarak 33 hamlede
tamamlanır; 32 ID her adımda korunur, sekiz gemi ve dört vagon ayrılır.

Altı viewport, büyük yazı, SafeArea, klavye, TR/EN, azaltılmış hareket; eski dialog,
tekrarlı dokunma, menü callback'i, undo/ayrılma, restart/pause, gerçek terminal ve
kurtarma sonuçları kapsanır. Altı mevcut analiz info'su import sıralaması ve
projedeki SDK uyumluluk export notlarıyla giderildi; genel/Core analiz temiz.

Core kodu değişmedi. Yerel web debug derlemesi başarılı; otomatik Chrome açma
policy reddi nedeniyle tarayıcı oynanışı/gerçek cihaz testi yapılmadı. Flutter
render kontrolü tarayıcı tipografisi veya cihaz performans testi yerine geçmez.
Kapsam/çalıştırma ve ayrı UI patch'leri [PROTOTYPE.md](PROTOTYPE.md) içindedir.

## GC-09 — Sonuç değerlendirme testleri

55 yeni test; toplam 236 Core testi. Envanter/manifest sayımı, aktif/bekleyen/
diğer-tren/depo/kuyruk yükleri, erken kazanma engelleri, çoklu ayrılma, boş kuyruk,
tek/çok hedef, depo onayı, LIFO, retrieval hakları, dolu depo ve blocker içindeki
başka yasal hareketler doğrulanır. Kategori/anlam/özellik/AND-OR ve gizli kabul,
kapasite/ağırlık, eksik matching/grup/ayrılma ile kesin hamlesizlik ayrılır.

Gerçek undo ve kapalı/reddedilmiş/uygunsuz maliyetli/onaylı checkpoint; son izinli
hamlede kazanma, kesin/belirsiz tükenme, sınırsız hamle, undo/restore sonrası
sonuçlar ve terminal komut reddi kapsanır. Nihai olay bir kez üretilir.
Önceki snapshot'lar, manifest kimlikleri, deterministik olay/sonuç sırası ve
180 konteyner/90 blocker yoğun örneği doğrulanır; uzun benchmark yoktur.

181 önceki test korunur. Son hamlede kazanma beklentisi güncellendi; üç GC-08
engel fixture'ına terminale geçmeden engeli sınamak için kalan yük eklendi.
Saf checkpoint callback sayacı otomatik sonuç değerlendirmesini de kapsar.
Core dart test ve dart analyze --fatal-infos; public API için hedefli mobil
Mobile application can access Game Core testi gereklidir. Genel mobil analiz
bulguları Core regresyonlarından ayrı raporlanır; UI dosyaları değiştirilmez.


GC-09 son doğrulaması: 236 Core testi ve 1 mobil bağlantı testi başarılı;
Core fatal-infos analizi temizdir. Genel workspace analizinde 6 mevcut mobil
info vardır: auth_screen ve mode_screens import sıralaması, harbor_stage ve
landing_scene deprecated Material importu, harbor_responsive_design_test içinde
aynı import ve sıralama. Önceki beşe ek auth_screen bulgusu GC-09 öncesi dosyada
mevcuttur; başlangıçtaki 172 mobil dosyanın hash'leri değişmemiştir.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Restorasyon doğrulaması

42 yeni testle toplam 181 Core testi: dört yolun undo'su, ardışık hak tüketimi,
sıfır/negatif hak, boş geçmiş, ret/bekleyen/query işlemleri, pause/resume, LIFO,
kapasite/ağırlık, blocker/vagon akışı, tek/çoklu ayrılma, ayrılma sonrası undo,
manifest/FIFO ve monoton sürüm doğrulanır. Eski/tekrarlı/farklı oturum komutları
ve yeniden kurulmuş sürümsüz komutlar kapsanır. Harici geçmiş enjeksiyonu kapalıdır.

Checkpoint testleri: varsayılan kapalı/Journey politikası, yetkilendirme,
tek kullanımlı/sonlu yetki, farklı oturum/yapılandırma/aynı-ID yeni oturum/dal,
no-op/gelecek/terk edilmiş ata, ayrılma sınırı, yetersiz hak/indirimli maliyet,
geri taşıma ve restore sayacını geri sarmama. Query callback çalıştırmaz;
execute bir kez çalıştırır. Eşdeğer komut dizileri deterministiktir.
180 konteyner/90 blocker örneğinde 30 taşıma ve 30 undo kimlikleri ve snapshot
paylaşımını korur; uzun benchmark veya yeni oyun limiti yoktur.

Core dart test ve dart analyze --fatal-infos temiz; hedefli mobil
Mobile application can access Game Core testi başarılıdır. Genel workspace
analizinde mevcut UI patch'lerinden 5 info vardır: mode_screens ve
harbor_responsive_design_test import sıralaması; harbor_stage, landing_scene ve
harbor_responsive_design_test deprecated Material importu. UI dosyaları korunur.

## GC-07 kapsamı

`game_engine_test.dart` 21 davranış/entegrasyon testi ekler. Önceki 118 test
korunarak toplam 139 Core testi geçti. Kök `dart analyze --fatal-infos` temiz;
hedefli 1 mobil public paket bağlantı testi başarılıdır.

- Sıfır tabanlı ready başlangıç, gerçek transfer referansı ve mod otoritesi;
  geçersiz hamle sınırı, matching referansı/katalog ID'si/başlangıç manifesti,
  kimlik çakışması ve eksik çoklu kural ilişkisi yapılandırma hataları.
- Açık başlatma, duraklatma/devam; yinelenen/geçersiz yaşam geçişleri, paused
  query erişimi ve taşıma reddi. Yaşamda yalnız sürüm, taşımada hamle/tur/sürüm +1.
- Query/seçim/onay beklemede sıfır tüketim; incomplete durumda kısmi hedef sunmama;
  çoklu seçim ve güncel seçimin gerçek matching ile tamamlanması.
- Kapasite/ağırlık/matching/yanlış hedef/engelli kaynak retlerinde aynı root ve
  owners; depo onayı/GS03, LIFO, geri taşımanın normal ve özel hak tüketimi.
- Bilinmeyen/linked grup güvenliği, açık hedef aşımının ertelenmesi; başarılı
  kabul sonrası eksik Cargo Balance koşulunda ayrılmama.
- Sınırsız Endless ve hamle sınırlı Journey; son izinli commit, sınır üstü taşımanın
  domain transfer çalıştırılmadan reddi, kazanma/kaybetme veya üretim çıkarmama.
- Session/expectedVersion ve tokensız stale source/target yeniden kontrolü;
  başarısızlıkta sürüm/sayaç ve akış olaylarının korunması.
- Çoklu tren/vagon, yeni cargo açılması, son yük sonrası vagon/gemi değişimleri;
  tek komutta iki geminin FIFO değişimi, dolu replacement'ı ikinci kez işlememe,
  diğer tren ve deponun korunması, tam manifest ve undo engeli.
- Olay tür/sırasının ve tek tüketim/akışın doğrulanması; query sırasını değiştirerek
  aynı start/pause/resume/depo/gemi/geri taşıma dizisinin tüm durum/olay determinismi.
- Gizli rule/ham Ship içermeyen player query'leri, güvenli hint sonucu, koleksiyon
  değişmezliği ve önceki GameState/başlangıç owners snapshot'larının korunması.

Eski matching validator davranışları GC-06 regresyonlarıyla doğrulandı.
Undo/sonuç/Future Move, replay,
görsel sahne veya performans benchmark'ı bu doğrulamanın parçası değildir.

## Korunan GC-06 kapsamı

`cargo_matching_test.dart` 22 davranış/entegrasyon testi ekler; önceki 96 test
korunarak toplam 118 Game Core testi geçti. Kök `dart analyze --fatal-infos`
temiz; public API için hedefli 1 mobil bağlantı testi başarılıdır.

- Kimlik tabanlı renk/kategori eşleşmesi ve uyuşmazlığı; sabit üretim listesi yok.
- Açık meyve/denizcilik test ilişkileri, tanımsız/simetrik/transitif/refleksif bağın
  türetilmemesi ve aynı kavram ID'sinin Türkçe/İngilizce etiketlerden bağımsızlığı.
- Özellik üyeliği/boyut ID'si; ağırlık ve tamsayı tüketimde eşitlik, alt/üst/aralık
  ve dahil sınır değerleri. Geçersiz aralık, NaN/sonsuz/negatif ve uyumsuz tiplerin reddi.
- İç içe AND/OR, çoklu gemi referansında açık all/any, eksik ilişki, boş ifade;
  yüklemenin koşul ilişkisini koruması. Eksik/bozuk dalın OR/AND ile gizlenmemesi.
- Tanımsız katalog ID/ref/semantik uç, yinelenen koşul/kimlik/ilişki; eksik alan
  veya yapılandırma ile geçerli uyuşmazlığın ayrı sonuçları.
- Gizli/hinted koşulların gerçek değerlendirmesi; sadece izinli visible ifade ve
  hint referansı, gizli veri/ID/tanı taşımayan oyuncu sonuçları; değişmez projeksiyonlar.
- Katalog/ifade giriş mutasyonundan ayrılma, derin birleşimde iteratif güvenlik,
  aynı veriyle deterministik sonuçlar.
- Gerçek engine.check ile tekli/çoklu/noTarget/incomplete hedefler; eşleşen OR
  ifadesinin fiziksel kapasite/ağırlık veya açık hedef aşımını geçersiz kılamaması.
- Gerçek motorla atomik başarı/ret, eski snapshot/kimlik kümesi, vagon değişimi,
  manifest/FIFO/undo engeli, otomatik depo boşaltmama; GS03 ve açık depo onayı/LIFO.
- Güncelliğini kaybetmiş hedefin yeniden doğrulanması; geri taşımanın matching'den
  ayrı olması ve grup bilgisi/bağlı yük/hak güvenliğinin korunması.

Küçük sözlük/etiket verileri yalnız test fixture'larıdır. Önceki callback testleri
regresyon olarak kalır; yeni testler üretim motorunu kullanır. Ağ/LLM/embedding,
tur/undo, grafik ve kapsam dışı özgün mekanik motorları geliştirilmez.

## Korunan GC-05 kapsamı

`cargo_transfers_test.dart` public API üzerinden 26 davranış testi ekler;
GC-01–GC-04'ün 70 testi korunarak toplam 96 Game Core testi geçti. Kök
`dart analyze --fatal-infos` temiz; hedefli 1 mobil paket bağlantı testi geçti.

- Vagon/vagon, vagon/gemi, depo/gemi ve ayrılmış/yeni aktif cargo çakışmaları;
  gelmemiş vagon/önceden yüklü kuyruk kimlikleri, global boyut tutarlılığı.
- Nesnesiz kaldırma makbuzunun ve çelişen tarihsel kaynağın reddi; gerçek konumun
  aktif/gelmemiş vagon, depo, aktif/kuyruk/ayrılmış gemi üyeliğinden türetilmesi.
- Dört taşıma yolu ve başarı başına aynı cargo nesnesi/sabit kimlik kümesi;
  dört yolu ardışık kullanan makbuz-LIFO-geri alma-gönderim senaryosu.
- Tekli otomatik/çoklu seçim, açık normal depo onayı, uygun gemi varken depo yasağı,
  eksik/deferred matching ile gemi veya depo hedefi oluşturmama.
- Kaynak doğru/hedef yanlış, hedef uygun/kaynak engelli veya gelmemiş; blocker
  bilgisinin korunması, stale kaynak ve artık dolmuş/aktif olmayan hedefin yeniden kontrolü.
- Farklı boyutlarla depo birim tüketimi, tam sınır/aşım, ağırlık sınırı eklememe;
  yerel push/pop, boş depo, yanlış cargo ve LIFO sırası/immutability.
- Geri taşıma başarısında bir hak tüketimi; hak yok, depo dolu, yanlış sahip,
  ayrılmış cargo, linked veya unknown üyelikte hakkın korunması. Fiziksel erişim
  kısıtı uydurmadan geminin seçilen bağımsız cargo'sunun geri alınması.
- Bütün tekli yollarda linked/unknown üyeliği güvenli reddetme; hedef aşımı açık
  politikasının işlem yapmaması ve depo fallback izni vermemesi.
- Kabulden sonra ek ayrılma koşulu eksik/ret ise gemide kalma; dolan geminin
  ayrılması/FIFO replacement, tam manifest, undo engeli ve otomatik depo boşaltmama.
- Aynı işlemde vagon değişimi/gemi değişimi, diğer trenin korunması, yeni açılanlar;
  GC-04 sabit nokta sıralı toplu ayrılma ve dolu replacement'ın tekrar işlenmemesi.
- Yasak yollar, bilinmeyen/aktif olmayan hedefler; her rette özgün root/yard/fleet/
  storage nesneleri, haklar, kuyruk, manifest ve olay listelerinin korunması.
- Ara kaynak önerisi sonrası ikinci kabul kontrolünde kontrollü hata enjeksiyonu:
  kısmi commit veya gerçekleşmiş akış olayı yayınlanmaması.
- Girdi/query/sonuç koleksiyonlarının değişmezliği ve public saf Dart regresyonları.

Normal callback fixture'ları saf/deterministiktir; hata enjeksiyonu testi ikinci
kabul kontrolünü bilerek reddeder ve yalnız rollback sınırını doğrular. Callback
testleri gerçek GC-06/GC-12 üretim motoru değildir. Tur/undo/sonuç motoru test edilmez.

## Korunan GC-04 kapsamı

`ship_management_test.dart` public API üzerinden 21 davranış testi ekler;
önceki 49 testle GC-04 sonunda 70 Game Core testi başarılıydı; bu regresyonlar korunur.

- Tam üç keyfi nokta, geçersiz adet/kimlik/aynı geminin tekrar ataması ve boş noktalar.
- Yaşam döngüsü üyeliği, FIFO aktivasyon, bilinmeyen/aktif olmayan/ayrılmış gemi,
  normal akışta tekrar kullanımı reddetme ve başarısızlıkta aynı snapshot.
- Veri odaklı hedef sınırları/varsayılan toplam; hedef üstü ama toplam içi politikanın
  tamamlanmamış sonucu, eski yerel yükleme sözleşmesinin korunması.
- Kapasite/ağırlığın bağımsızlığı ve sınır eşitliği; checker olmadan kapasite
  adayının kesin hedef sayılmaması; tek/multiple/noTarget/incomplete sonuçları.
- Tek kabul edilmiş hedef yanında deferred alternatif, oyuncu hedefinin ret/yeniden
  doğrulaması, dolan veya replacement sonrası ayrılmış eski hedefin reddi.
- Boş/hedefe ulaşmamış/maksimum ağırlığa ulaşmış geminin ayrılmaması; ek koşulun
  eksik/rejected/deferred/satisfied durumları ve fake Cargo Balance geçişi olmaması.
- 0–5 gemide ilk üç güvenli önizleme, tüketmeme, FIFO baş/son eleman, dış üretici append.
- Tam outgoing manifest/kaynak kimliği, nokta kimliği ve replacement'ın yük almaması;
  ayrılma sonucunda undo engeli ve sonuç koleksiyonlarının değişmezliği.
- İki/üç geminin nokta ID sırası; giriş sırası bağımsızlığı, yetersiz/boş kuyruk,
  dolu yeni gelenlerin aynı işlemde ayrılmaması ve her ilk geminin bir kez kontrolü.
- Tüm yaşam durumlarında cargo kimlik/boyut tutarlılığı; dış giriş mutasyonu,
  eski filo/gemi/kuyruk, public API ve GC-03 regresyonlarının korunması.

Test callback'leri deterministik fixture politikalarıdır, üretim GC-06 motoru değildir.
Kuyruk boşalmasının oyun sonucu ve ayrılma kaydının undo algoritması olduğu test edilmez.

## Korunan GC-03 kapsamı

- Çoklu tren/vagon, değişken aktif sınırlar ve kanonik sahiplik/sıra.
- Kaynak çelişkileri, tekrar eden tren/vagon/yük kimlikleri ve trenler arası boyut tutarlılığı.
- Görünür engelli yük, aktif olmayan kaynağın reddi, doğrudan bloker kimliği.
- A→B→C zinciri, bağımsız D ve tek blokerin birden fazla çocuğu açması.
- Kendine/döngüsel/eksik/vagon dışı/yinelenen ilişkiler; çoklu bloker ve özel
  gizlilik destek sınırları. Döngüler sessizce düzeltilmez.
- Geçerli/engelli/eksik/yanlış kaynak/ikinci kaldırma; eski snapshot'ın korunması,
  yeni erişilebilirler ve son yük sonrası boşalma.
- Başlangıçta tüm vagonlar ve yapılandırılmış sıralı akış; erken değiştirmeme,
  doğru sıradaki bekleyeni aktive etme, son vagon sonrası üretmeme.
- Bir trende kaldırma/akışın diğer trenin aynı snapshot'ını koruması.
- Yan yana/üst üste başlangıç anchor'ları; geometriden erişim uydurmama.
- Sayı/tüketim ölçüleri; aktif/bekleyen yük ayrımı; koleksiyon/sonuç değişmezliği.

## Korunan GC-01/GC-02 regresyonları

Testler `package:game_core/game_core.dart` public girişinden çalışır. GC-01'in
geçerli kimlik, genel geometri, değişmezlik, koleksiyon bütünlüğü, enum ve saf
Dart sınır testleri korunur. Gemiye grid/yönelim girdisi gerektiren fixture'lar
CargoSize ve birim kapasite yaklaşımına güncellenir; oyuncu döndürmesi test edilmez.

- Pozitif/geçersiz boyut tanımları, ağırlık ve birim kapasiteleri.
- Farklı ve üç sabit boyuta bağlı olmayan yükler; boyuttan türeyen ağırlık.
- Kullanılan/kalan kapasite ve ağırlık; iki sınıra ayrı ayrı ve tam ulaşma/aşma.
- Kapasitesi uygun/ağırlığı uygunsuz ve tersi; yinelenen yük kimliği ve tutarsız boyut tanımı.
- Geçersiz, eksik veya eşleştirmesi belirsiz kabulde orijinal verinin aynı kalması.
- Geçerli kabulde yeni gemi snapshot'ı; kaynak nesnenin/kimliğin korunması.
- Bütün adayların değerlendirilmesi; uygun birden çok gemide hedef seçilmemesi.
- Checker bağlantısının accepted/rejected/deferred durumları; GC-06 gerçek motor testleri yukarıdadır.
- Gemi/depo birim tutarlılığı; koleksiyonların dış giriş mutasyonundan ayrılması.
- Vagon görünürlük ve engel verisinin ayrı/immutable olması; önceki gizli yük
  fixture'ı VG04'ün görünür temel yük şartına göre güncellendi.
- Public paket bağlantısı ve Flutter/Flame/platform bağımsızlığı.

Fixture sayıları üretim boyut-ağırlık tablosu değildir. Yardımcı geometrinin
korunması eski manuel gemi bulmacasının paralel test edilmesi anlamına gelmez.

## Komutlar

Depo kökünde `C:\dev\flutter\bin\dart.bat analyze --fatal-infos`.
`packages/game_core` içinde `C:\dev\flutter\bin\dart.bat test`.
Public API değişikliği nedeniyle `apps/mobile` içinde hedefli bağlantı regresyonu:

```powershell
C:\dev\flutter\bin\flutter.bat test --no-pub test/app_test.dart --plain-name "Mobile application can access Game Core"
```

İlgisiz UI matrisi, APK/iOS/web release, CI ve benchmark çalıştırılmaz.

## Gelecek görevler; henüz doğrulanmış davranış değildir

Undo/nihai sonuç, rezervasyon/Future Move, grup/dönüşüm atomikliği,
yeni Cargo Balance, undo/kontrol noktaları, mod kayıtları ve çözücü gerçek
uygulamalarıyla test edilecektir. Her temel bölüm ücretli yardımsız çözülebilmeli;
çözücü zaman aşımı çözülemezlik kanıtı sayılmamalıdır.
