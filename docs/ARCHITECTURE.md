# Sail & Solve — Mimari

## Final Core update (2026-12-03)

Pure Core now includes deterministic search, certified constrained generation, canonical checkpoint hydration and safe settled-wave archives. Game Content and Level Tools are initialized as offline workspace packages; rendering remains separate.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Core now owns Endless refill/stages, assistance and canonical replay snapshots. Mobile owns profile/run leases, serialized local writes and disposable session controllers.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Campaign, session and persistence boundaries

Pure Dart `game_core` owns immutable JourneyCampaign/Port/Group/Level, validation,
unlock/version checks, JourneyAttempt, terminal JourneyLevelResult and
JourneyProgress. `game_content` and `level_tools` are uninitialized placeholders;
no new package or dependency is introduced. Mobile's development adapter references
the existing authored fixtures, caches one visual/configuration level and exposes
lightweight catalog metadata/configuration factories. It does not hold eight live
sessions. Catalog construction validates factories once, not on every frame.

JourneyController owns one authorized JourneyLaunch and one HarborSession. Session
replacement disposes listeners/timers, invalidates old animations/checkpoints and
uses a new attempt ID. HarborSession samples a monotonic injectable GameClock,
accounts explicit pause/animation policy and pulses at one second only for timed
content. All commands and outcomes remain in the central GameEngine. UI reads
progress; it cannot invent results. Time-only updates preserve ownership version.

AppSession serializes read/write operations and publishes state only after a
successful store write. Completed result records, not game snapshots, are stored
in additive LocalAppData schema 1 under owner (guest/local + profile ID), then
campaign ID. Launches bind the owner and identity epoch; changed-profile results
are rejected even after queued writes. Controller listeners invalidate stale UI.
Attempt IDs make terminal callbacks and retries idempotent. Unknown data is retained,
unsupported/corrupt progress is blocked, and unsupported/corrupt outer files are
write protected until valid reload or explicit user clear. Existing preferences,
profile, avatar and onboarding survive result writes. Reset profile creates a new
identity while retaining old histories under their old owners.

A failed write leaves published data unchanged and terminal retry state in memory;
next-level navigation remains unavailable. Process exit can lose that unsaved
result, and the exit confirmation says so. The existing store provides no new
crash-atomic/device-durability guarantee, encryption or cloud synchronization.

## GC-14 - Transformation and lineage architecture

GameConfiguration.transformation initializes one TransformationState inside the
existing CargoTransferState. Its bounded output entries are actual station-bay
owners and are included by allCargo/locate. CargoLineage stores historical cargo,
consumed/live proof sets, root indexes and immutable transformation records. It
has no independent mutable physical inventory. Ordinary transfer/Future/group
successors carry the same ledger; disabled levels retain their fixed-ID invariant.

GameEngine's transformation part performs read-only preflight and one atomic
commit. Ordered input conditions use CargoMatchingEngine.evaluateCondition.
Records include recipe/version, operation sequence, state version, typed source
addresses, station/area output location and retired group IDs. New IDs use reserved
ct/<state-version>/<operation-sequence>/<output-index>; startup rejects that prefix
for authored roots. Convert always creates a new ID. Monotonic state versions
prevent abandoned branches from recreating the same output identity.

History entries carry either a nullable ordinary transfer result or a distinct
TransformationResult. Snapshot restoration reuses exact owner/lineage snapshots
and preserves the minimum remaining station rights. Existing departure and pending
Future barriers remain. Full-group consumption filters retired groups from player
views; group definitions remain historical level data and revive on legal undo.

Immediate-choice enumeration is budgeted, iterative and deterministic. Budget
exhaustion reports incomplete rather than deadlock. Authoring satisfiability uses the existing matcher over catalog identities and
authored sizes, with a 10,000-candidate technical validation ceiling per condition;
unsupported complexity rejects configuration safely. No general solver or lineage
recursion was added. HarborDragController caches transformation choices by session,
version and area; rendering frames do not search recipes or recompute lineage.

## GC-13B.2 - Integration boundary

The temporary CargoTransferState prohibition on balance plus Consequence was
removed. Existing Consequence owner validation and CargoTransfers area preflight
are reused. Ship.withLoadedCargo removes original region assignments while
preserving survivors and the next sequence. Retrieval is enabled only by explicit
CargoBalanceConfiguration.vacancyPolicy; no alternate balance engine was added.

GameQueries exposes compact immutable GameBalanceView summaries through
GameShipView.balance/projectedBalance and departureBlockedByBalance. Summaries
include axis weights, tolerances, and suitability; existing ship fields expose
actual/max/reserved total weight. previewBalance validates one single command or
an approved whole-group distribution before forecasting against live reservations.
It neither moves cargo nor exposes hidden matching rules or allocation maps.

HarborDragController caches public previews at gesture start, clearing them on
cancel, stale session/version, and completion. An ambiguous group distribution is
not guessed. HarborSession remains the sole presentation bridge to GameEngine.
No Core computations occur in tilt animation frames. BalancedShipMotion rotates
the complete hull/deck visual with bounded angle and fixed hit testing; reduced
motion uses zero angle. Existing arrival/departure translations remain separate.

## GC-12 — Linked Cargo ve atomik grup transferi

LinkedCargoConfiguration ve LinkedCargoGroup yalnız sabit ID referansları, açık kurallar ve isteğe bağlı ortak gecikme tutar. Mevcut sahiplik CargoTransferState, bekleme FutureMoveState üzerinden türetilir; ikinci cargo deposu yoktur. GameConfiguration grup kaydını tekil transfer ve Consequence girişlerinde yetkili kaynak olarak uygular; bağımsız groupStatus callback'i kuralı aşamaz.

TransferCargoGroup beklenen sürüm ve session kimliği taşır. Normal ve grup sonuçları ortak commit/history/events/outcome yolunu kullanır. CargoTransferResult grup kaynak/hedeflerini tek kayıt olarak taşır. GameQueries grup seçeneklerini ve oyuncu görünümünü sunar. Mobil yalnız komut gönderir; eşzamanlı sprite animasyonları motoru yeniden çalıştırmaz.

## GC-11 — Bağlantılı alanlar

entities/consequence.dart: CargoArea mevcut train/point/storage kimliklerini
referanslar; AreaTransferPoint yön, politika ve açık maliyetleri tutar.
ConsequenceCargoState ek TemporaryStorage ve TransferPointCargo sahiplerini
CargoTransferState'in tek global kimlik doğrulamasına bağlar. Konum alanı vagon
treninden, depo bağlantısından veya transfer noktasının receiving area kaydından
türetilir; ikinci registry veya görünmez cargo kopyası yoktur.

consequence_transfers.dart CargoTransfers'ın bir part'ıdır. Alan preflight ve
salt okunur seçenekler aynı doğrulayıcıyı kullanır. ShipTargets yalnız erişilebilir
noktalardaki global gemileri aday gösterir. GameEngine mevcut TransferCargo,
GC-10 tur işleyişi, sonuç ve snapshot restorasyonunu kullanır. Ek depo/nokta
üyeliği undo/checkpoint bütünlük kontrolüne dahildir.

GameQueries güvenli alan/nokta/hedef/depo görünümü sunar; gizli matching ifadeleri
açılmaz. Mobil alan odağı yalnız sunum durumudur; sürükleme biletini geçersiz
kılar, GameState'i değiştirmez. HarborCargoDraggable bilet/zarfı jest boyunca
sabit tutar; geçersiz bırakma ve rebuild sonrası aynı başlangıç biletini kapatır.

## GC-10 — Durum ve işlem sınırı

entities/future_move.dart bölüm politikasını, değişmez işlem referanslarını ve
iptal bakiyesini tanımlar. Kilit/rezervasyon türetilir; PendingCargoTransfer bir
CargoContainer kopyası veya sahibi değildir. Ardıl GameState yalnız merkezi
GameEngine tarafından kurulur. CargoTransfers.prepare kaynak/hedefi doğrular,
execute commit'te aynı kontrolleri ve mevcut atomik akışları kullanır.
ShipTargets/CargoAcceptance gerçek + rezerve kapasite/ağırlık ve hedef aşımını
birlikte değerlendirir; ShipFlow rezervasyonlu gemiyi ayrılmadan tutar.
Motor part'ı mevcut tur sayacı ve GC-09 _complete sınırını kullanır; saat,
ikinci motor, platform bağımlılığı veya yeni paket yoktur.

GameQueries yalnız güvenli gecikme/kilit/kalan tur/bekleme/iptal ve sayısal
rezervasyon bilgisi sunar; gizli matching ifadeleri eklenmez. Mobil HarborSession
sürümlü komutları sarar; widget'lar kural kararı vermez. PRO-03 animasyonları
sonuçtaki bütün transfer manifestlerini okuyabilir.

## PRO-02 — Arena, etkileşim ve tek otorite

Core değişikliği mevcut Wagon grafiğinin bütün kenarlarını doğrulamasıyla
sınırlıdır. Kahn geçişi dallanmış/paylaşımlı bağımlılıkları ve uzun zincirleri
recursion kullanmadan işler. Kaynak, tren/vagon sahipliği, transfer, undo,
checkpoint ve sonuç sınırları yeniden yazılmaz.

ArenaPlacement/ArenaLayout saf görsel metadatadır: GridPosition anchor/depth,
layer, GridSize footprint, visualHeight, CargoRotation, drawOrder. Kapasite/ağırlık
kopyalanmaz. Layout ilk yapılandırmayla ID/anchor/layer uyumunu, sınırları,
engelleyicinin önde çizilmesini ve ilişkisiz örtüşme olmamasını doğrular.
Kontrol muhafazakâr bounding-box kontrolüdür; fizik simülasyonu değildir.
Çizim için değişmez backToFront listesi, hit testing için ayrı gövde ClipPath'i
kullanılır. Saydam köşeler alttaki nesnenin etkileşimini çalmaz.

HarborSession tek GameState tutar. HarborDragController'ın aktif/pending biletleri
yalnız UI işlemleridir; blok veya konum kaydı değildir. Başlangıç anında yakalanan
session/version/source, güncel Core sorgusu ve merkezi komutla yeniden doğrulanır.
Onay, pause, restart, menü, eski jest ve animasyon callback'leri referans/oturum
kontrolleriyle ayrılır. Birden fazla eşzamanlı sürükleme veya çift commit yoktur.

DenseHarborScreen sabit dock/depo arasında InteractiveViewer kullanır. Kamera
Core durumunu değiştirmez; overview, pan, pinch ve +/- gerçek kontrollerdir.
Küçük çizimler için yakınlaştırma ve erişilebilir yük seçimi bulunur. Uzun basma
yükü, kısa sürükleme boş zemin/kamera hareketini seçer. HUD sade; büyük yazı ve
yatay ekranda kontroller yeniden dizilir, ayrıntılar scrollable pause/manifest
panellerindedir. Animasyon source/target hareketi, açılma, vagon akışı ve gerçek
ayrılma manifestinden beslenen gemi geçişiyle sınırlıdır; oyun turunu üretmez.

HarborPrototypeScreen varsayılan yeni arenadır; classic:true ve pause panelindeki
PRO-01 seçeneği LegacyHarborPrototypeScreen'i açar. Eski bölüm/ekran silinmedi.
Canvas gövdesi ve jest katmanı ayrı olduğundan sprite değişimi Core'u etkilemez.
Vagonlar arası fiziksel bloker/örtüşme bu aşamada desteklenmez.

## GC-09 — Merkezi sonuç sınırı

GameConfiguration.initialCargoIds başlangıç CargoTransferState envanterinden bir
kez üretilen değişmez kimlik kümesidir; yeni konum kayıt sistemi değildir.
GameOutcomeEvaluator anlık üyelikten bütünlüğü ve ayrılmış manifestleri sayar,
CargoAccessibility/CargoTransfers.options/ShipTargets kurallarını yeniden kullanır.
Deneme transferi, snapshot kopyası veya gelecek hamle dizisi taraması yapmaz.
Konum/hedef sorgularının mevcut maliyeti korunur; solver/benchmark eklenmedi.

GameEngine önce komutu ve atomik transferi doğrular, mevcut otomatik akışları
bir kez tamamlar, sayaç/geçmiş/ayrılma sınırını kurar, sonra _complete içinde
sonucu değerlendirir. Sonuç aynı sürümdeki yeni GameState'e bağlanır; ayrıca sürüm
tüketmez. Start, pause/resume, başarılı undo ve checkpoint işlemleri de bu sınırdan
geçer. Ret orijinal state/rapor/owners/hakları ve boş olay listesini korur.

GameState.outcome ready başlangıçta null'dır; GameQueries.outcome ready için
sessionNotActive raporu, başarılı komut sonrasında kayıtlı değişmez raporu verir.
Paused değerlendirmesi de sessionNotActive olup terminal değildir; resume yeniden
değerlendirir. Won/lost sonucu dondurulur, tüm komutlar sessionCompleted ile
reddedilir. gameWon/gameLost mevcut olayların sonuna bir kez eklenir.

GameEngine.checkpointRecoveryIssue saf politikayı içeren tam kontrolü paylaşır;
GC-08'in yapısal checkpoint sorguları authorize çalıştırmaz. Sonuç değerlendirmesi
authorize çağırabildiğinden callback saf/deterministik olmalı, tüketim veya dış
yan etki yapmamalıdır. Ek hedef/gelecek devam callback'leri de aynı sözleşmededir.
Hiçbir raporda ham Ship, gizli koşul kimliği/ifadesi veya matching tanısı bulunmaz.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Geçmiş ve restorasyon sınırı

GameEngine tek ardıl GameState üreticisidir. Özel constructor'lı UndoHistoryEntry
kalıcı bağlı yığındır: before GameState, komut ve mevcut CargoTransferResult
referanslarını taşır. Ekleme/çıkarma O(1) düğüm değişimidir; sabit yapılandırma,
katalog ve eski geçmiş listeleri kopyalanmaz. İkinci sahiplik modeli yoktur.
Manifest kontrolü değişmez ayrılmış gemi nesnelerini karşılaştırır; checkpoint
ata araması geçmiş derinliğiyle orantılıdır. Yapay oyun limiti eklenmedi.

Özel oturum soy kimliği aynı session/level ID'leriyle açılmış yeni oturumu ayırır.
State yalnız son yayımlanan checkpoint yetkisini kabul eder. Dışarıdan
constructor/copyWith ile geçmiş enjekte edilemez. Restore mevcut yapılandırmayı,
yaşam durumunu, sürüm çizgisini ve restore sayacını korur. Gerektiğinde yalnız
CargoTransferState wrapper'ı kurulur; yard/fleet/storage aynen paylaşılır.

Yeni üç komut expectedVersion ister. İlk undo/checkpoint restore'dan sonra
TransferCargo da sürüm ister (versionRequired); yeniden kurulmuş eski sürümsüz
komutlar kaynak eski konuma dönünce geçerli olmaz. GC-07'nin restorasyon öncesi
sürümsüz çağrıları korunur; yeni entegrasyon güncel sürümü kullanmalıdır.
Ayrı replay kayıt sistemi veya komut nesnesi koleksiyonu eklenmedi.

CheckpointPolicy sonlu restoreLimit ve saf authorize callback'i ister.
Callback null ile reddeder veya açık undo maliyeti verir; maliyet geri sarılan
hamlelerden az olamaz ve güncel bakiyeye sığmalıdır. Bu koruma nihai ekonomi
kararı değildir. Validator süre/hamle sınırlarını ayrıca doğrular. Query callback
çalıştırmaz, yalnız yapısal uygunluğu gösterir; execute bir kez yetkilendirir.
Olaylar mevcut sonuçta bir kez üretilir; ret enum issue ile bildirilir.

## Temel sınırlar

`apps/mobile` Flutter uygulamasıdır; mevcut Application/Infrastructure/Presentation,
yerel profil kaydı ve ARB dilleri korunur. `packages/game_core` saf Dart'tır;
Flutter, Flame, platform depolaması, grafik, animasyon ve widget durumuna bağımlı değildir.
Yeni bağımlılık yoktur. Gelecek oyun kaydı mevcut profil deposundan bağımsız kalır.
Public giriş `package:game_core/game_core.dart` ve `gameCorePackageName` korunur.

## GC-07 merkezi oturum ve komut işleme — uygulandı

`GameConfiguration` yapılandırma ID'si, mod, mevcut `initialTransfer`, matching
kataloğu, isteğe bağlı pozitif `moveLimit` ve saf grup/ek ayrılma callback'lerini
tutar. Mevcut transfer constructor'ının kimlik/konum bütünlüğü yeniden yazılmaz.
Başlangıçtaki bütün aktif/kuyruk/ayrılmış gemilerin kural referansları, cargo katalog
kimlikleri ve yüklü manifestlerin eşleşmesi doğrulanır. GC-06'nın `validateShip`
ve `validateCargoIdentities` kontrolleri başlangıç/runtime arasında paylaşılır.
Kaynak/depo cargo'sunda eksik opsiyonel alan query sırasında incomplete olabilir;
tanımsız verilmiş kimlik veya uyumsuz başlangıç manifesti configuration hatasıdır.

`GameState.initial` session ID, configuration, tek `CargoTransferState`, ready
durumu ve turn/movesUsed/version=0 kurar. Mod ve kalan hamle yapılandırmadan
türetilir; owners/haklar kopyalanmaz. Ardıl constructor private'dır, public copyWith
yoktur; normal oturum geçişlerini yalnız `GameEngine.execute` üretir.

Kapalı `GameCommand` ailesi `StartGame`, `PauseGame`, `ResumeGame`, `TransferCargo`
tipleridir. TransferCargo mevcut CargoTransferCommand'ı sarar. Her komut sessionId
ve isteğe bağlı expectedVersion taşır. Query'ler ayrı `GameQueries` üzerinden salt okunurdur.

Teknik yürütme sırası:

1. Değişmez/doğrulanmış state'te session ID ve beklenen sürüm kontrol edilir.
2. Yaşam geçişi veya active taşıma gereği doğrulanır; transfer için hamle sınırı kontrol edilir.
3. CargoTransfers mevcut kaynak/erişim, grup, hedef ve gerçek matching kontrollerini
   çalıştırır; kaynak/hedef, TrainFlow ve ShipFlow tek atomik sonuçta güncellenir.
4. Ret, seçim veya depo onayı beklemede aynı GameState döner. Hiç gerçekleşmiş olay
   yayınlanmaz; CargoTransferResult ayrıntısı korunur. Akışlar ikinci kez çalıştırılmaz.
5. Başarıda transfer sonucu sarılır; turn/movesUsed/version bir artar. Sayaç artışı
   temsil edilemiyorsa işlem önceden reddedilir. Ayrılma manifesti/undo engeli korunur.

Ready→Start→active, active→Pause→paused, paused→Resume→active uygulanır. Yaşam
komutları owners/sayaçları korur, sürümü bir artırır; yinelenen geçiş ret olur.
Sürüm örneği ready 0, start 1, ilk taşıma 2'dir. Paused/ready query yapılabilir;
taşıma yalnız active durumda çalışır. Hamle sınırının son hakkı commit olur;
sonraki transfer reddedilir, state active kalır ve win/lose üretilmez.

`GameCommandResult` applied/selectionRequired/storageConfirmationRequired/rejected,
aynı/yeni state, mevcut transfer sonucu, hamle/tur deltası, sınır ve undo engeli
bilgisi sağlar. Olay listesi değişmez ve tek sefer üretilir: cargoMoved→yeni açılanlar→
boşalan/ayrılan/aktive vagonlar→her geminin departure/replacement çifti→hamle/tur→
varsa hamle sınırı→undo engeli. Tren sorgu ve sabit nokta ID sırası korunur. Bu
yalnız normal taşımanın teknik sonuç sırasıdır; event bus/stream veya gelişmiş
mekaniklerin kesin işlem sırası değildir. Detaylar transfer kaydında kalır; olaylar
kind/kimlik/sayısal değer taşır, kullanıcı metni içermez.

`GameQueries.snapshot/selectCargo/locate/matching` hazır/aktif/duraklatılmış ve
hamlesi tükenmiş oturumda okunabilir. Mevcut CargoAccessibility ve transfer query'leri
yeniden kullanılır. `GamePlayerView` aktif tren/vagon, erişilebilir/engelli cargo,
üç yükleme noktası, kapasite/ağırlık, güvenli kuyruk üçlüsü, depo ve hakları sunar.
`GameShipView` raw Ship veya gizli koşul ID'si içermez; GC-06 playerView kullanır.
`GameSelection` yalnız kesin hedeflerin ship/point ID'lerini verir; incomplete
sonuçtaki kısmi adaylar hedef olarak sunulmaz. `matching` yalnız aktif gemi için
GC-06 playerResult döndürür. Ham domain state/config/transfer tanıları oyuncu query
görünümü değildir; presentation güvenli projeksiyonları kullanmalıdır.

Undo/checkpoint, sonuç, replay/kayıt formatı, bekleme/Future Move, gerçek zaman,
üretim ve görsel sahne eklenmedi. GC-08 eski snapshot/undo engelini, GC-09 kalan
hamle ve ilerleme bilgisini ileride kullanabilir. Yeni düşük cargo/kat limiti yoktur.

## GC-02/GC-03/GC-04 veri modeli

- `CargoSize`: bölümce sağlanan opak boyut kimliği, pozitif kapasite birimleri ve
  pozitif/sonlu ağırlık. `CargoContainer` bunları tanımdan okur; bağımsız ağırlık override'ı yoktur.
- Konteyner özellikleri renk, kategori, çevrimdışı kelime/anlam ve diğer özellik
  kimliklerini taşır. Veri taşımak, eşleştirme kurallarını uygulamak değildir.
- `ShipCapacity` toplam birim, maksimum ağırlık ve pozitif `targetUnits` taşır;
  hedef toplamı aşamaz, varsayılan toplamdır. Gemi ızgarası değildir.
- `Ship` yüklü konteynerleri/kabul koşulu referanslarını ve türetilmiş kullanılan,
  kalan kapasite/ağırlık değerlerini taşır. Bozuk aggregate construction reddedilir.
- `TemporaryStorage` aynı kapasite birimleriyle tutarlı, değişmez LIFO snapshot'ıdır.
- `WagonCargoAccess` doğrudan engel ve başlangıç anchor/kat verisini taşır.
  Temel yüklerin özellikleri görünürdür; erişim aktiflik ve doğrudan engelden türetilir.
- `GridSize`, `GridPosition`, `CargoRotation` yardımcı geometri olarak korunur.
  Konteyner/gemi kabulü bunları gerektirmez; `Wagon.gridSize` isteğe bağlıdır.

Manuel gemi yerleşimi ve oyuncu döndürme mimarisi paralel olarak sürdürülmez.
Eski constructor alanları kontrollü olarak değiştirilmiştir; eski yaklaşımı
yaşatan grid-kapasite veya serbest ağırlık uyumluluk yolu eklenmemiştir.

## Kabul ve sınırlı snapshot yükleme

`CargoAcceptanceValidator.evaluate` null/eksik giriş, çelişkili boyut tanımı,
aynı gemide yinelenen yük, boş kapasite ve ağırlık sınırını kontrol eder.
Sonuç anlamlı enum nedenleri taşır. Kapasite/ağırlık constructor'ları temel
geçersiz değerleri, gemi/depo constructor'ları tutarsız mevcut toplamları reddeder.

`CargoMatchingCheck` saf/deterministik callback bağlantısıdır; GC-06 gerçek motoru
bu sözleşmeye `CargoMatchingEngine.check` ile bağlanır.
Koşul referansı olup checker bulunmuyorsa sonuç `requiresMatching` olur;
gemiye yüklenmiş gibi gösterilmez. Gerçek AND/OR, renk ve anlam değerlendirmesi
aşağıdaki GC-06 motorundadır; callback yokluğu kabul oluşturmaz.

`evaluateCandidates` bütün gemilerin değerlendirmelerini girdi sırasıyla verir.
Bu sıra hedef önceliği değildir; tek uygun aday varsayımı veya first-fit seçimi yoktur.
Aktif filo doğrulaması ve üç gemi sınırı GC-04'te aşağıdaki `ShipFleet` ile uygulanır.
`evaluateCandidates` yerel API'si filo hedef seçimi yerine geçmez; sıra öncelik değildir.
Aday havuzunun kendi içinde yinelenen yüklü kimlikleri ve çelişkili boyut
tanımları yine temel veri hatasıdır; seçilen yükün bilinen boyut tanımıyla
çelişkisi boş bir gemide kabul edilerek atlanamaz.

`CargoLoading.tryLoad` kabulde yeni bir gemi snapshot'ı, ret veya bekleyen
eşleştirmede aynı gemiyi döndürür. Kaynak yükü silmez, global oyun durumuna commit
etmez, hamle tüketmez ve gemi ayrılmaz. Bu API tam taşıma komutu değildir;
GC-05 `CargoTransfers` kaynak/hedef değişimini tek yetkili sonuçta birleştirir.

## GC-04 filo, hedef ve ayrılma — uygulandı

- Mevcut `LoadingPoint` isteğe bağlı `ship` ve kimliği koruyan `withShip` ile genişletildi.
  `ShipFleet` tam üç benzersiz noktayı `EntityId.value.compareTo` sırasına alır.
  Yaşam durumu `ShipLifecycle.queued/active/departed` yalnız üyelikten türetilir.
  Aktif/kuyruk/ayrılmış ship ID'leri, yüklü cargo ID'leri ve boyut tanımları birlikte
  doğrulanır. Ayrılmış manifestler snapshot'ta kalır; normal akışta geri çağrı yoktur.
- `ShipQueue` değişmez FIFO, `takeNext`, `appended` ve ilk üçü sunan `preview`
  sağlar. `ShipPreview` yalnız kimlik/kapasite/hedef/maksimum ağırlık taşır;
  kabul koşulları, ipuçları ve yük özellikleri sunum önizlemesine taşınmaz.
- `CargoAcceptanceValidator.evaluateCapacity` sadece fiziksel kontrol yapar.
  `ShipTargets.evaluate` fiziksel adaylar ve doğrulanmış hedefleri ayrı sunar.
  Filo düzeyinde checker eksikse boş koşul listesi bile tam eşleşme sayılmaz.
  Eksik/deferred kabul `incomplete`; tek tam hedef `automatic`, çok hedef
  `playerChoice`, kesin sıfır hedef `noTarget` olur. Depoya izin vermez.
- `ShipTargets.evaluateSelected` güncel filo üzerinden kabulü tekrar kontrol eder.
  `ShipFlow.tryLoad` aktif hedefi tekrar doğrulayıp yerel yeni filo üretir; kaynak
  kaldırmaz veya otomatik ayrılmayla global taşıma commit'i oluşturmaz.
- `ShipFlow.activateNext/fillVacancies/enqueue` önceden tanımlı veriyi işler;
  üretim, keyfi kuyruk seçimi ve ayrılmış kimliğin tekrar kullanımı yoktur.
- `readiness` boş olmayan, hedefe tam eşit ve constructor ile ağırlığı doğrulanmış
  aktif gemide ek koşulları değerlendirir. Yapılandırılmış `departureConditionIds`
  için `ShipDepartureCheck` yoksa `incomplete`; Cargo Balance hesabı yoktur.
  Toplam kapasite içinde hedef aşımı `requiresPolicy`/eksik hazır olma sonucudur.
- `departShip/departReady` önce hazır olmayı değerlendirir, sonra yeni snapshot
  üretir. Toplu işlem başlangıçtaki aktif gemileri bir kez kontrol edip nokta ID
  sırasıyla FIFO tüketir; gelen dolu gemi aynı işlemde tekrar ayrılmaz. Kuyruk
  yoksa boş nokta kalır, oyun sonucu üretilmez. `ShipDeparture` tam manifest,
  nokta ve replacement taşır; `ShipFlowResult` arrivals/departures/readiness,
  güncel fleet ve `preventsUndo` sunar. Undo motoru değildir.
- Hatalı işlem aynı filo nesnesini döndürür; kuyruk/manifest/kayıt değişmez.
  Constructor veri ihlalleri `ArgumentError`, işlemler yerelleştirilebilir enum
  kodları kullanır. Tüm dış koleksiyonlar defensive copy ile korunur.

GC-05 kaynak/depo entegrasyonu bu yerel sonuçları atomik birleştirir;
GC-06 eşleştirme motoru aşağıda uygulanmıştır. Yerel kaynak/hedef önerileri ayrı ayrı mobil
uygulamaya bağlanmaz. Mobil uygulama değiştirilmedi; tam oynanış henüz hazır değildir.

## GC-05 atomik taşıma sınırı — uygulandı

`CargoTransferState` yalnız `yard`, `fleet`, `storage`, yapılandırılmış negatif
olmayan `remainingRetrievals` taşır; tam GameState veya tur motoru değildir.
`locate` gerçek üyelikten `CargoLocation` türetir. `CargoAddress` komutun beklediği
kaynak sahibidir; ayrı konum kaydı tutulmaz. Aktif/gelmemiş vagon, depo,
aktif/ayrılmış gemi ve mevcut GC-04 verisindeki yüklü kuyruk gemisi ayırt edilir.
Kuyruktaki cargo kimlik kontrolüne dahildir, seçilebilir kaynak/hedef değildir.

Constructor canlı cargo ID'lerinin ve CargoSize tanımlarının tüm sistemlerde
tutarlılığını doğrular. Vagon `removedCargoIds` geçmiş makbuzdur: ikinci canlı
konum sayılmaz, fakat cargo nesnesi depo veya gemi manifestinde bulunmalıdır.
Makbuzu olup nesnesi kaybolan snapshot ve çelişen tarihsel kaynak reddedilir.
Her başarıda önceki/sonraki cargo kimlik kümeleri de karşılaştırılır.

`StorageFlow.push/pop` yalnız yerel değişmez önerilerdir; global taşıma için
`CargoTransfers.execute` kullanılmalıdır. Komut cargo ID, beklenen kaynak adresi,
hedef türü/isteğe bağlı ship ID ve normal depo için açık `confirmStorage` taşır.
Görsel koordinat veya yönelim yoktur. `options` salt okunur; otomatik hedef,
oyuncu seçimi, depo onayı, geri taşıma, seçenek yok, eksik ve geçersiz sonuçlarını ayırır.

İşlem sırası:

1. Güncel kaynak konumu/erişimi, beklenen sahip ve izin verilen yol doğrulanır.
2. Güvenilir `CargoGroupCheck` tekli bağımsızlığı kanıtlar; yok/unknown eksik,
   linked desteklenmeyen grup veya geri alınamaz yük sonucudur. Grup motoru yoktur.
3. `ShipTargets` güncel tam hedefleri hesaplar. Çok hedef seçim gerektirir;
   normal vagon-depo yalnız kesin hedef yokken, kapasite ve açık onayla mümkündür.
4. `CargoRemoval`/`StorageFlow.pop` veya aktif manifestten kaldırma ara önerisi
   hazırlanır. Vagon kaynakta `TrainFlow.advance` yalnız ilgili trende çalışır.
5. Gemi hedefte `ShipFlow.tryLoad` tekrar doğrular ve `departReady` uygulanır;
   depo hedefte push yapılır. Geri taşıma hakkı yalnız başarılı retrieval için azalır.
6. Birleşik snapshot ve kimlik korunumu doğrulanıp tek sonuç yayınlanır. Ara ret
   aynı özgün state'i, sıfır tüketim ve hiçbir gerçekleşmiş akış olayıyla döndürür.

Yükleme kabulü ayrı, ayrılma hazır olma ayrı karardır: ek ayrılma koşulu eksik/ret
ise geçerli yükleme commit olur, gemi ayrılmaz; `ShipFlowResult.readiness` bunu
bildirir. Hedef aşımı `requiresPolicy` ise kabul gerçekleşmez. FIFO'nun nokta ID
sırası/sonlu işlemi korunur; yeni gemi depoyu otomatik boşaltmaz.

`CargoTransferResult` gerçekleşmiş `before/after`, cargo ID, yeni state,
`newlyAccessible`, boşalan wagon ID, `TrainFlowResult`, `ShipFlowResult`, harcanan
geri taşıma hakkı ve `preventsUndo` sunar. After gerçek konumdur; gemi ayrılmışsa
ayrılmış manifesti gösterir. Ret nedenleri domain enum'larıdır, UI metni değildir.
Sorgu/seçim/onay/ret başarı sayılmaz; `isExecuted` yalnız commit sonrası true olur.

Matching/grup/ayrılma callback'leri saf ve deterministik olmalıdır. Kabul bağlantısı
tek başına bir motor değildir; GC-06 bu bağlantıyı gerçek motorla doldurur.
Rezervasyon, kilit, tam grup, tur, undo, kayıt, skor ve
kazanma/kaybetme bu sınırda uygulanmaz.

## GC-06 eşleştirme motoru — uygulandı

`MatchingCatalog` bölümce tanımlı renk/kategori/özellik/boyut/kavram kimliklerini,
`SemanticRelation` yönlü kayıtlarını ve ID→`MatchCondition` tanımlarını değişmez
tutar. Yinelenen tanım ve tanımsız beklenen ID/ilişki referansı construction sırasında
`MatchingDataException` ile reddedilir. Anlamsal sorgu önceden indekslenmiş açık
bağlantıyı kullanır; transitif/simetrik/refleksif kapanış ve dış servis yoktur.

`MatchExpression` kapalı, tip güvenli veri ailesidir: `ColorMatch`, `CategoryMatch`,
`ConceptMatch`, `FeatureMatch`, `SizeMatch`, `WeightMatch`, `CapacityUnitsMatch`,
`CombinedMatch`. Sayısal karşılaştırmalar dahil uçlarla aralık/eşitlik/alt/üst sınır
sağlar. Desteklenmeyen türler ifade edilemez; string dönüşümü, dinamik özellik adı
ve genel programlama dili yoktur. Birleşik ifadeler boş olamaz. Ağaç doğrulama ve
değerlendirme iteratiftir; bir cargo içinde paylaşılan alt ağaç tekrar hesaplanmaz.

`Ship.acceptanceConditionIds` mevcut katalog referanslarıdır; tek referans doğrudan
değerlendirilir. Çoklu referansta yeni isteğe bağlı `acceptanceCombination` açık
`all/any` seçmelidir; null ilişki tamamlanmamıştır. `withLoadedCargo` ve mevcut
yerel/atomik yükleme yolları bu alanı korur. Paralel gemi/kabul modeli eklenmedi.

`CargoMatchingEngine.evaluate` `CargoMatchResult` döndürür: `matched/notMatched/
incomplete/invalid`, enum tanılar ve izinli hint ID'leri. Sağlanmış kimlikler katalogla
doğrulanır; eksik gerekli alan ve eksik yapılandırma tamamlanmamıştır. Geçerli
fakat uyuşmayan cargo normal ret olur. Eksik/geçersiz değerlendirme başarılı OR
veya başarısız AND dalıyla maskelenmez. `check` mevcut üçlü callback'e köprüdür;
invalid/incomplete→deferred, notMatched→rejected, matched→accepted.

Bağlantı: `CargoTransfers(matching: engine.check, groups: authoritativeGroupCheck)`.
Aynı engine `ShipTargets.evaluate(..., matching: engine.check)` ve `ShipFlow`
tarafından kullanılabilir. Transfer sorgusu ve işlem anı doğrulaması mevcut
koordinatörden geçer; yeni transfer motoru oluşturulmaz. Fiziksel kontroller
eşleştirmeden önce yapılır. Ret/eksikte özgün snapshot, depo, hak, kuyruk ve olaylar
korunur; normal depo GS03 ve açık onay/LIFO, FIFO ve grup güvenliği değişmez.

`MatchCondition.visibility` visible/hinted/hidden bilgisidir; değerlendirme her
durumda gerçek ifadeyi kullanır. `playerView(ship)` yalnız görünür ifadeleri ve
izinli hint referanslarını verir. `evaluate(...).playerResult` sadece durum/hint
ID'leri taşır; kural, gizli condition ID'si, beklenen değer veya dahili tanı taşımaz.
Ayrıntılı domain katalog/sonuçlar oyuncu görünümü değildir; UI güvenli projeksiyonları
kullanmalıdır. Mevcut kabul callback'i yalnız karar taşır; ipucu ayrıntısı gerektiğinde
aynı motorun `evaluate` sonucu okunur. Tam GC-17 yardım motoru veya UI eklenmedi.

## GC-03 kaynak ve akış davranışı — uygulandı

`TrainYard` mevcut `Train`/`Wagon` modellerini sahiplenir; paralel tren sınıfı veya
global gemi/depo konum yöneticisi değildir. Tren, vagon ve bilinen yük kimlikleri
çakışamaz; boyut tanımları trenler arasında da tutarlı olmalıdır. Kaynak tren,
vagon ve sıra `CargoSource` sorgu görünümünde bu tek sahiplik ağacından türetilir.
`CargoContainer.sourceWagonId` verilmişse mevcut vagon üyeliğiyle eşleşmelidir.

Wagon yaşam durumu `notArrived/active/departed`; vagon sırası yalnızca Train'in
listesindedir. Ayrılmış vagon boş olmalıdır. Temel VG04 verisinde eksik erişim
bildirimi görünür/engelsiz olarak tamamlanır; açıkça gizli yük yapılandırması
desteklenmeyen veri olarak reddedilir, yeni gizli yük kuralı uydurulmaz.

`CargoAccessibility` seçim/engel/scope sorgularını deterministik tren→vagon→yük
sırasıyla verir. Engel grafiği sadece doğrudan referanslara dayanır; fizik motoru
yoktur. Kendine/eksik/vagon dışı referans, yinelenen ilişki ve döngü reddedilir.
PRO-02 güncellemesi: döngü kontrolü bütün kenarlarda iteratif Kahn geçişidir; aynı-vagon çoklu doğrudan bloker desteklenir.

`CargoRemoval.tryRemove` erişilebilir aktif yük için yalnızca yeni kaynak yard
snapshot'ı önerir; eski snapshot değişmez. Yük üyeliği kaldırılır, sadece o ID'ye
referanslar temizlenir, yeni erişilebilir yükler ve boşalma bilgisi döner.
Kimlik-only `removedCargoIds`, tekrar kaldırmayı `alreadyRemoved` olarak ayırır;
undo, global konum veya oyun geçmişi değildir. Başarısız sonuç aynı yard'ı döndürür.
Domain kodları ve bloker ID'leri UI metinlerinden ayrıdır; tur/hamle motoru yoktur.

`Train.initial` temiz bölüm verisinden tüm-vagonlar veya yapılandırılmış aktif
sınırla sıralı başlangıcı kurar. `TrainFlow.advance` ayrı bir mantıksal adımdır:
o trende boş aktifleri ayırır, açılan slotları kendi sırasındaki bekleyenlerle
doldurur. Başka trenin snapshot'ı korunur. Yeni aktive edilen boş vagon aynı
çağrıda tekrar atlanmaz; sonraki açık akış değerlendirmesine bırakılır.

Kaynak kaldırma ile akış değerlendirmesi bilerek ayrıdır. Gerçek hedef doğrulaması
ve kaynak/hedef commit'i olmadan bu yardımcılar mobil uygulamaya bağlanmaz.
Future Move yükü gerçekten kaldırılmadan, sadece bekletilerek diğer yükleri açmaz;
kilit/zamanlayıcı motoru ve grup bütünlüğü kontrolleri ileriki görevlere aittir.

Kalan yük sayısı ve tüketim birimleri aktif+henüz gelmemiş yüklerden türetilir;
aktif yük sayısı ayrıca sunulur. Bunlar fiziksel m³ veya global dünya kazanma
sayacı değildir; Endless üretim algoritması uygulanmaz.

## Determinizm ve değişmezlik

Listeler/setler kopyalanarak değişmez tutulur. Kimlikler, aynı boyut kimliğinin
tanım tutarlılığı ve koleksiyon bütünlüğü doğrulanır. Sayaçlar dışarıdan verilmez;
yüklü veriden türetilir. Kapasite sınırı toplamadan önce kontrol edilerek tamsayı
taşması önlenir; sonlu olarak temsil edilemeyen ağırlık toplamı reddedilir.
Rastgele üretim, zaman/animasyon bağı, gizli hedef seçimi veya tolerans eklenmez.

## Sonraki işler

Tek yetkili motor yaklaşımı korunur. GC-04 gemi/FIFO, GC-05 atomik taşıma ve GC-06
eşleştirme ve GC-07 merkezi oturum/normal komut/tur yönetimi tamamlandı. GC-08 ve
GC-09 başlatılmadı. Future Move,
rezervasyonlar, grup taşıması, Cargo Balance, dönüşüm, undo/kontrol noktaları ve
çözücü bu görevde uygulanmaz. Görsel otomatik istifleme presentation veya ayrı
yerleşim bileşenine ait olabilir; Core piksel/Blender konumu bilmez.
