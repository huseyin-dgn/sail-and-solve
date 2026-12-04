# Sail & Solve — Bölüm verisi ve domain sözleşmesi

## Final Core update (2026-12-03)

Generated recipe/export schema 1 carries materialized content and replay certificates. Endless schema 2 adds a canonical checkpoint and short journal suffix, with validated schema 1 migration and explicit archive policy.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Optional GameConfiguration.endless/assistance and JourneyLevel.stars are typed development contracts. Endless snapshot schema 1 validates provider/configuration versions and canonical replay; legacy Journey star absence means unknown.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Journey catalog and saved-result contract

`JourneyCampaign` declares id/version/status/startLevelId/versionPolicy plus sorted
ports, groups and levels. Each level declares stable id/version/order, port/group,
localized name key, difficulty, development/production/unavailable status,
predecessor, exact mechanic set, verified-solution flag and configuration factory.
Validation rejects duplicate IDs/orders, invalid references, cycles/nonlinear
predecessors, invalid start, unavailable gaps, unverified playable content,
configuration identity/mode/dock mismatches and mechanic flag mismatches. Production
catalogs cannot silently include development content. These are in-memory typed
contracts; a production external level-file format is still open.

Development campaign `journey-development` version 1 uses two ports/groups. All
levels are version 1 in this order:

| ID | Mechanic profile |
| --- | --- |
| dense-simple | Normal; campaign-only 300000 ms and two checkpoint restores |
| dense-medium | Normal dense arena |
| development-future-move | Future Move |
| development-consequence | Consequence + Future Move |
| development-linked-cargo | Linked Cargo + Future Move |
| development-cargo-balance | Cargo Balance |
| development-transformation | Cargo Transformation |
| development-transformation-combined | All five |

JourneyProgress schema 1 stores campaign ID/version and result records keyed by
attempt ID: level ID/version, win/loss, actual moves, nullable active milliseconds,
completed/initial root goals and mechanic counters. It stores neither snapshots nor
credentials. Completion/best results require exact current level version. Reorder
uses stable IDs; already completed levels remain replayable. Removed/old-version
records remain archived; changed levels require a current-version win for unlock.
Older campaign versions may load; a future campaign version or unknown schema is
blocked and retained rather than replaced with empty progress. Duplicate attempt
IDs and malformed records are rejected. Unknown progress/app fields are retained.
Legacy outer schema 1 without journeyProfiles loads as empty Journey history.

## GC-14 - Authored transformation contract

GameConfiguration accepts optional TransformationConfiguration. Disabled
configuration requires empty recipe/station lists; enabled configuration requires
both. candidateBudget is explicitly positive; undoPolicy is nullable (no rewind)
or TransformationUndoPolicy.preserveSpentRights.

A TransformationRecipe requires id, positive version, kind, ordered inputConditionIds,
fully authored output specs (CargoSize + CargoProperties, including color/category),
positive rightCost/requiredCapacity, nonempty sources, outputPolicy.stationBay,
outputTransport.immediate, groupPolicy, consumeMove, advanceTurn and visibility.
Input conditions refer to MatchingCatalog, with its existing color/category/size/
weight/semantic/feature expressions. Unknown refs and conflicting sizes reject at
configuration. Hidden recipes are omitted from player queries and previews.

A TransformationStation requires id, enabled, positive capacityUnits and
outputCapacityUnits, nonnegative station rights, recipe IDs and area IDs. Recipe
requirements/output sizes must fit. Consequence stations require known permitted
areas; non-Consequence stations require an empty area set. No production values
are supplied. Simultaneous read-only selection is the supported interaction;
real ingredient storage/queues inside a station are not enabled.

TransformCargo requires sessionId, expectedVersion, stationId, recipeId, ordered
sources (cargo ID -> CargoAddress), and an area ID when Consequence is active.
The station bay is an explicit CargoLocationKind.stationOutput source for ordinary
ship loading or another authored same-station recipe. There is no JSON save format.

The GC-14 development profiles have 24 authored roots. Merge consumes two raw red
cargo into one 3-unit red output; Split replaces a raw 2-unit blue cargo with two
1-unit outputs; Convert changes raw purple to ready red. All three operations are
required because ships accept only ready cargo. Each costs one of three station
rights and one move/turn. Capacities/tolerances are test data, not production policy.

## GC-13B.2 - Explicit vacancy configuration and examples

Balance removal is opt-in in addition to the existing level/ship balance setup:

```dart
CargoBalanceConfiguration(
  loadingOrder: [CargoRegion.frontLeft, CargoRegion.rearRight,
    CargoRegion.frontRight, CargoRegion.rearLeft],
  frontRearTolerance: 2,
  leftRightTolerance: 2,
  vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
)
```

These are development values, never production defaults. Omit vacancyPolicy to
keep balance-enabled retrieval safely incomplete. Existing GC-13A/B.1 levels
remain valid and retain their loading and departure behavior. Future Move still
requires explicit `balanceReservationOrder: CargoBalanceReservationOrder.issueSequence`.

`CargoBalanceDevelopmentLevel.build()` authors 24 cargo identities using the
medium irregular arena, six ships, three global docks, a deterministic walkthrough,
weights 1/3 by source wagon, explicit cycle/tolerances, two retrievals, and LIFO.
`combined: true` retains the existing two Consequence areas and two Linked Cargo
groups; delayed blue group and one independent delayed cargo use the same ledger.
`moveLimit`/`undoLimit` are explicit fixture overrides for loss/recovery tests.
There is no new persistent level/save format or production level package.

## GC-12 — Linked Cargo ve atomik grup transferi

GC-12 Dart fixture sözleşmesi (JSON üretim şeması değildir):

```dart
LinkedCargoConfiguration(
  enabled: true,
  groups: [LinkedCargoGroup(
    id: EntityId('pair'),
    memberIds: [EntityId('a'), EntityId('b')],
    initialWagonId: EntityId('wagon'),
    rules: LinkedCargoRules(colorId: EntityId('red'), categoryId: EntityId('tools')),
    delayTurns: 2,
  )],
  cost: LinkedCargoCost(consumeMove: true, advanceTurn: true),
)
```

Üye sayısı 2–3, üyelik tekil ve aynı başlangıç vagonundadır. delayTurns verilmezse tüm üyelerin Future Move gecikmeleri aynı olmalıdır. Farklı gecikmeler için min/max seçilmez; açık ortak gecikme gerekir. Gecikmeli grup Future Move açıkken GC-10'un 1 hamle/1 tur sözleşmesini korur. Grupların üretim maliyetleri bu örnekten çıkarılmaz.

## GC-11 — Consequence alan sözleşmesi

CargoTransferState.consequence isteğe bağlı ConsequenceCargoState'tir;
GameConfiguration.consequence aynı değişmez configuration referansını sunar.
Kapalı yapılandırma boş alan/nokta ve boş ek sahipler ister. Açık yapılandırma:

- Tam iki benzersiz CargoArea: id, trainIds, loadingPointIds, storageId,
  transferPointIds. Her mevcut tren tam bir alandadır; vagonlar kopyalanmaz.
- En az bir benzersiz AreaTransferPoint: id, fromAreaId, toAreaId, direction
  (forward/bidirectional), policy (direct/unlimitedHolding), nullable cost,
  releaseCost, releaseOrder, releaseTargets, directTarget. Referanslar iki yönde
  doğrulanır; aynı uç veya bilinmeyen alan/gemi noktası/depo reddedilir.
- cost/releaseCost = ConsequenceActionCost(consumeMove, advanceTurn); iki bayrak
  zorunludur. Null alanlar üretim varsayımı oluşturmaz, ilgili yolu kapatır.
- Holding releaseOrder any/fifo/lifo nokta genelinde uygulanır; releaseTargets
  shipOnly/shipOrStorage. directTarget.selectedShip komutta somut gemi ister;
  diğer olası doğrudan varış politikaları tanımlanmadı.
- shared depoda iki alan aynı mevcut storageId'yi kullanır. separate depoda
  primary storage ve bir additionalStorages üyesi ayrı IDs/kapasite/LIFO taşır.
- cargo listesi TransferPointCargo(cargo, pointId, areaId) gerçek sahipliğidir.
  Kapasite alanı yoktur. Direct noktaya başlangıç yükü veya çift kimlik reddedilir.

CargoDestination.areaTransfer(pointId, targetAreaId, directShipId?) ve komutun
areaId'si açık kaynak/hedef bağlamıdır. Ortak depo ve paylaşılan gemiden çıkışta
alan seçimi zorunludur; Consequence komutları expectedVersion ister.
Future Move pending kaydı nullable areaId'yi de korur. Kalıcı JSON/kayıt formatı yoktur.

## GC-10 — Future Move veri sözleşmesi

GameConfiguration.futureMove isteğe bağlıdır; yokluğu eski davranışı korur.
FutureMoveConfiguration: enabled, delays (cargo ID → pozitif tam tur),
maxPending (etkinken pozitif), cancellationLimit (negatif olmayan),
cancellationConsumesMove (true/false/null). Haritada olmayan yük normaldir.
Sıfır/negatif gecikme, negatif hak/sınır ve bulunmayan cargo referansı reddedilir.
Kapalı yapılandırma boş harita ve sıfır hak/sınır ister. Null iptal maliyeti
iptali kapatır; üretim değeri atanmaz. Gecikme gemiye gönderimde uygulanır.

PendingCargoTransfer: id, sequence, cargoId, source, shipId, pointId,
issuedTurn, completionTurn, reservedCapacity, reservedWeight, status.
Durum pending/completed/cancelled/failed; kimlikler oturum içindeki artan sıra
numarasından gelir. issuedTurn komutun ilerlettiği tur, completionTurn bunun
D tur sonrasıdır. Kaynak tek gerçek sahibi kalır. FutureMoveState operations,
nextSequence ve cancellationsRemaining taşır; kilit/rezervasyon pending'den türetilir.
Tamamlanmış/iptal edilmiş kayıt tekrar uygulanmaz. Değişmez model gelecekteki
kayda uygundur; JSON/kalıcı restore formatı ve checkpoint ekonomisi tanımlanmadı.

## PRO-02 — Arena verisi ve public API ekleri

| Model / alan | Sözleşme |
| --- | --- |
| WagonCargoAccess.blockedBy | Aynı vagondaki sıfır veya çok sayıda benzersiz ID; bütün blokerler kalkmadan erişim yok. |
| Wagon | Bütün kenarlarda O(V+E) iteratif döngü kontrolü; öz/eksik/yinelenen/vagon dışı ilişki reddi korunur. |
| ArenaPlacement | cargoId, GridPosition anchor (x/depth), layer, GridSize footprint (görsel genişlik/uzunluk), visualHeight, CargoRotation, drawOrder. Kapasite birimi değildir. |
| ArenaLayout | size, değişmez placements/byId/backToFront; tam ID ve başlangıç source metadata uyumu, sınır ve yetkili örtüşme doğrulaması. |
| DenseArenaExamples / ArenaExample | simple/medium/hard; 12/24/36 yük ve 2/4/6 mantıksal vagon. Sabit üretim limiti değildir. |
| DenseArenaLevel | GameConfiguration, doğrulanmış görsel layout, elle yazılmış başarılı walkthrough; solver değildir. |
| HarborDragTicket | Gerçek jest başlangıcındaki session/version/source içeren HarborSelection ve jest kimliği. Dışarıdan ticket oluşturulamaz. |
| HarborDragController | begin/accepts/prepare/commit/cancel; yalnız sunum işlemi, gerçek hareket HarborSession/GameEngine üzerinden. |
| PendingHarborDrop | UI depo onayı/tek commit bileti; GameState rezervasyonu değildir. |
| HarborPrototypeScreen | Varsayılan PRO-02. classic:true eski PRO-01 ekranını ve yapılandırmasını korur. |

Anchor'lar geliştirme örneklerinde ortak görsel düzleme authored edilir; vagon
sahipliği ve referans scope'u aynıdır. Görsel y projeksiyonu layer'dan etkilenir;
çizim formülü/sprite ölçüsü değişebilir, erişim kuralı değişmez. Döndürme statik
bölüm verisidir; oyuncu cargo veya gemi slotu döndürmez. Vagonlar arası fiziksel
engelleme, JSON/parser, üretim yerleşim sistemi veya dönüşüm lineage eklenmedi.

## GC-09 — Public API ve prototip bağlantısı

| API | Sözleşme |
| --- | --- |
| GameConfiguration.initialCargoIds | Başlangıçtan bir kez türetilen değişmez envanter; her snapshot'ta paylaşılır. |
| journeyGoal / JourneyGoalCheck | Opsiyonel saf ek Journey hedefi; satisfied/unsatisfied/incomplete. Yoksa ek hedef yoktur. |
| outcomeContinuation / OutcomeContinuationCheck | Opsiyonel saf none/pending/recoveryAvailable/incomplete sinyali; varsayılan gelecekteki mekanik/yardım var sayılmaz. |
| GameSessionStatus | ready, active, paused, won, lost; terminalden dönüş yoktur. |
| GameState.outcome / isTerminal | Başlangıç ready'de outcome null; başarılı komutla yeni snapshot'a bağlı değişmez sonuç. |
| GameOutcomeKind / GameOutcomeReason | Devam/kurtarma/belirsiz/kazanma/kaybetme ve yerelleştirilebilir enum nedenleri. |
| GameOutcome | mode, sessionId, configurationId, kind/reason, initialCargoCount, shippedCargoCount, remainingCargoCount, activeShipCargoCount, departedShipCount, movesUsed, turn, legalMoves, recovery. |
| GameLegalMoves | wagonToShip/wagonToStorage/storageToShip/shipToStorage sayıları, count/hasLegalMove, isIncomplete. Sınır veya aktif olmayan oturumda yasal hamle yoktur. |
| GameRecoveryOptions | Gerçek undo, tam doğrulanmış checkpoint, açık external sinyali; isAvailable. |
| GameOutcomeEvaluator | Salt okunur evaluate/ legalMoves; transfer veya akış çalıştırmaz. |
| GameQueries.outcome / legalMoves | Sonuç raporu ve anlık yasal seçenekler; GamePlayerView.outcome aynı güvenli rapordur. |
| GameCommandResult.outcome | Başarı/ret snapshot'ının sonucu; ret eski sonucu korur. |
| gameWon / gameLost | Mevcut GameEventKind ekleri; terminal geçişinde bir kez, son olay olarak. |
| sessionCompleted | Terminal oturumdaki komut reddi; durum/sürüm/hak değişmez. |

İlk prototip GameState.initial → StartGame → TransferCargo(expectedVersion:
state.version) zincirini kullanabilir. Seçim/onay GameQueries ile sunulur; sonuç
GameCommandResult.outcome veya GameQueries.outcome ile okunur. Undo/checkpoint
sonrası aynı API güncellenmiş sonucu verir. JSON/parser, süre, puan/ödül, yeniden
başlatma veya terminal checkpoint restorasyonu eklenmedi.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Public Dart API ekleri

| API | Sözleşme |
| --- | --- |
| GameConfiguration.undoLimit | Negatif olmayan int; verilmezse 0. Üretim hak sayısı atanmaz. |
| GameConfiguration.checkpointPolicy | Opsiyonel; yoksa kapalı. Journey gerekir. |
| CheckpointPolicy | Sonlu negatif olmayan restoreLimit; saf authorize(current, checkpoint, moves) null ile ret veya int maliyet döndürür. Maliyet geri sarılan hamle sayısından az olamaz, güncel undo bakiyesine sığmalıdır. |
| GameState | undoRemaining, history/historyLength, undoBarrierVersion, checkpoint, checkpointRestoresUsed; dışarıdan değiştirilemez. |
| UndoHistoryEntry | Motor üretir: before, command, mevcut transfer result, length. |
| UndoCommand | sessionId, zorunlu expectedVersion; başarı bir undo hakkı tüketir. |
| CreateCheckpoint | sessionId, zorunlu expectedVersion; sonuç GameCommandResult.checkpoint. |
| GameCheckpoint | Motor üretir: snapshot, sessionId/configurationId. Harici constructor/serialization yoktur. |
| RestoreCheckpoint | sessionId, zorunlu expectedVersion, yayımlanmış checkpoint; başarı yetkiyi tüketir. |
| GameQueries | undoRemaining/canUndo/undoIssue/hasUndoBarrier; canCreateCheckpoint/checkpointCreationIssue; canRestoreCheckpoint/checkpointRestoreIssue. Restore sorgusu yalnız yapısal uygunluktur. |
| GamePlayerView | undoRemaining/canUndo/undoIssue, hasUndoBarrier, hasCheckpoint, canCreateCheckpoint/checkpointCreationIssue; ham geçmiş/gizli kurallar yoktur. |
| GameEventKind | undoCompleted, undoRightConsumed, stateRestored, checkpointCreated, checkpointRestored; ret mevcut status/issue ile bildirilir. |

İlk restorasyondan sonra sürümsüz TransferCargo versionRequired ile reddedilir.
Hamle/tur geri yüklenir; güncel sürüm, restore sayacı ve tüketilmiş haklar geri
dönmez. JSON/parser, kalıcı format veya senkronizasyon eklenmedi. Nihai checkpoint
politikası API'nin hazır olmasıyla kesinleşmiş sayılmaz.

## Durum

GC-07 merkezi oturum/komut verisini genişletir. Tam JSON/parser, üretim boyut
tablosu veya oynanabilir örnek bölüm eklenmez. Aşağıdaki tablo mevcut Dart API'sidir.

| Model | Güncel veri ve doğrulama |
| --- | --- |
| `EntityId` | Opak, boş/kenar boşluklu/ASCII kontrol karakterli olmayan kimlik; normalizasyon veya rastgele üretim yok. |
| `CargoSize` | `id`, pozitif tamsayı `capacityUnits`, pozitif/sonlu `weight`. Boyutların sayısı/değerleri bölümden gelir. |
| `CargoProperties` | İsteğe bağlı `colorId`, `categoryId`, çevrimdışı `wordId`, değişmez/tekrarsız `featureIds`; GC-06 katalog kimlikleriyle değerlendirilir. |
| `CargoContainer` | `id`, `size`, `properties`, isteğe bağlı orijinal `sourceWagonId`; ağırlık/tüketim size tanımından okunur. Grid/yönelim gerekmez. |
| `ShipCapacity` | Pozitif tamsayı `totalUnits`, pozitif/sonlu `maxWeight`, isteğe bağlı pozitif `targetUnits <= totalUnits` (varsayılan toplam); manuel koordinat yok. |
| `Ship` | `id`, `capacity`, değişmez/tekrarsız `loadedCargo`, `acceptanceConditionIds`, çoklu referans için açık `acceptanceCombination`, `departureConditionIds`; toplamlar türetilir. |
| `MatchingCatalog` | Bölümün renk/kategori/özellik/boyut/kavram ID kümeleri, yönlü `relations`, ID→`conditions`; tekrarlı/tanımsız tanım reddedilir. |
| `MatchCondition` | `id`, tip güvenli `expression`, `visibility` (visible/hinted/hidden), isteğe bağlı `hintId`; hinted için hint zorunlu. |
| `MatchExpression` | Color/Category/Concept/Feature/Size eşleştirmesi, Weight/CapacityUnits dahil aralıkları, boş olmayan all/any `CombinedMatch`. |
| `SemanticRelation` | `cargoConceptId`→`targetConceptId` açık bağlantısı; iki uç kavram kataloğunda tanımlı olmalı. |
| `LoadingPoint` | Sabit `id`, boş olabilen `ship`; gemi değişiminde nokta kimliği korunur. |
| `ShipFleet` | Tam üç benzersiz nokta, `queue`, `departedShips`; yaşam durumu üyelikten türetilir. Noktalar opak ID metninin `String.compareTo` sırasındadır. |
| `ShipQueue` | Önceden tanımlı değişmez FIFO `ships`; ilk üç için güvenli, tüketmeyen `preview`. |
| `ShipPreview` | Sadece `id`, `totalUnits`, `targetUnits`, `maxWeight`; gizli koşul/ipuçları ve cargo özellikleri yok. |
| `TemporaryStorage` | `id`, pozitif tamsayı `capacity`, alttan üste değişmez cargo; kullanılan/kalan birim, `top`, `isEmpty`, `canAccept`, `canRemove` sorguları. Ağırlık sınırı yok. |
| `CargoTransferState` | `yard`, `fleet`, `storage`, bölümce verilen negatif olmayan `remainingRetrievals`; tüm canlı cargo ID ve boyutları doğrulanır. Tam GameState değildir. |
| `CargoLocation` / `CargoAddress` | Gerçek üyelikten konum/erişim/gönderilmiş bilgisi ve blocker ID'leri; komutta beklenen tür ve sahip kimliği. Ayrı mutable konum kaydı yok. |
| `CargoTransferCommand` | `cargoId`, beklenen `source`, `destination`, normal vagon-depo için açık `confirmStorage`; ship hedefi tek uygun gemide boş bırakılabilir. |
| `Wagon` | `id`, cargo, isteğe bağlı `gridSize`, `access`, `status`, değişmez `removedCargoIds`; canlı/kaldırılmış kimlikler çakışamaz. |
| `WagonCargoAccess` | `cargoId`, `isVisible`, değişmez `blockedBy`, isteğe bağlı `position`, negatif olmayan `layer`; fizik simülasyonu değildir. |
| `Train` | `id`, sıralı/değişmez wagons, `flowPolicy`; aktif/bekleyen/ayrılmış vagonlar listeden türetilir. |
| `WagonFlowPolicy` | `allAtStart` veya pozitif yapılandırılmış `activeWagonLimit` ile `sequential`. Sabit aktif adet yoktur. |
| `TrainYard` | Değişmez trains; tren/vagon/bilinen yük kimlikleri ve boyut tanımları trenler arasında doğrulanır. |
| `CargoSource` | Kaynak tren/vagon/sıra ve canlı yük veya kaldırılmış kimlik için türetilmiş salt-okunur sorgu görünümü. |
| Yardımcı geometri | Pozitif `GridSize`, negatif olmayan yerel `GridPosition`, dört `CargoRotation`. Oyun kapasitesi veya manuel gemi kontrolü değildir. |
| Mod/zorluk | Journey/Endless; kolay/orta/zor/uzman. Sayısal zorluk formülü yoktur. |
| `GameConfiguration` | `id`, `mode`, `initialTransfer`, `matchingCatalog` girdisi, isteğe bağlı pozitif `moveLimit`, saf grup/ayrılma politikaları. Başlangıç katalog ve manifest uyumu doğrulanır. |
| `GameState` | `sessionId`, configuration, tek transfer, ready/active/paused, sıfır tabanlı turn/movesUsed/version; mod ve kalan hamle türetilir. |
| `GameCommand` | StartGame/PauseGame/ResumeGame veya mevcut CargoTransferCommand'ı saran TransferCargo; sessionId ve isteğe bağlı expectedVersion. |
| `GameCommandResult` | applied/seçim/onay/ret ayrımı, state, mevcut transfer kaydı, değişmez sıralı olaylar ve tüketim/undo/sınır bilgisi. |

## Kapasite ve ağırlık

Teknik temsil kapasitede pozitif tamsayı kuantumları kullanır. Bu birim hücre,
konteyner adedi veya 1/2/3 boyut tablosu değildir; bölüm istediği pozitif tüketimi
tanımlar. Daha ince ölçek gerekiyorsa bütün ilgili kapasite/tüketimler aynı
ölçekte verilmelidir. Sabit üretim boyutları, dönüşüm oranı veya üst sınır uydurulmaz.

Kullanılan birim yük tüketimleri toplamı; kalan birim toplam eksi kullanılandır.
Gemi ve depo toplamı aşamaz. Doluluk hedefi `targetUnits` ile tam eşitliktir;
varsayılan hedef toplam kapasitedir. Ayrılma ayrıca aktiflik, boş olmama ve ek
koşullar gerektirir. Hedef üstü ama toplam içi yük kabul politikası açık kaldığından
`requiresPolicy` sonucu değişiklik yapmaz. Ağırlık tek başına doluluk hedefi değildir.
Boyut aynı zamanda ağırlığı belirler; serbest konteyner ağırlığı yoktur. Aynı
aggregate/tren/aday havuzunda aynı boyut ID'sinin çelişen tanımı reddedilir.
Tam bölüm kataloğunun doğrulanması gelecekteki bölüm validator'ına aittir.

Ağırlıklar mevcut `num` temsiliyle sonlu ve pozitiftir; fiziksel birim, üretim
tablosu, sınıflandırma eşiği ve kalıcı sayısal hassasiyet politikası henüz seçilmez.
GC-02 örtük epsilon/tolerans eklemez. Temsil edilemeyen toplam geçersiz veridir.

## Koşullar ve kaynak verisi

Koşul kimlikleri GC-06 kataloğundaki birden çok veya birleşik kuralı referanslar.
Liste sırası AND/OR veya öncelik anlamına gelmez; çoklu referansta
`acceptanceCombination` açık all/any seçmelidir. Tek referans doğrudan değerlendirilir.
Yerel kabulde checker yokken koşullu kabul belirsizdir. GC-04 filo hedef API'sinde
koşul listesi boş olsa da checker olmadan tam kabul kanıtı verilmez. `CargoMatchingCheck`
bağlantısına `CargoMatchingEngine.check` bağlanır. Ek ayrılma koşulları `ShipDepartureCheck`
ile değerlendirilebilir; yapılandırılmış koşul checker olmadan hazır sayılmaz.
Kelime/anlam verisi önceden hazırlanmış çevrimdışı kataloğa aittir; API çağrısı yoktur.

Kaynak vagon ID'si tarihsel kaynaktır; güncel konum gibi yeniden yazılmaz.
Yük vagondayken verilmiş kaynak ID'si üyelikle eşleşmelidir. Kaynak tren/vagon
ilişkisi ve sıra ayrı bağımsız alanlarda tutulmaz; sahiplikten türetilir.

## VG01–VG06 kaynak verisi

GC-02'nin eksik erişim bildirimi belirsizliği, temel VG04 kapsamında değişmiştir:
belirtilmeyen ilişki görünür/engelsiz olarak tamamlanır. İlişki listesi kanonik yük
sırasına getirilir. Engellenen yükün bütün tanımlı eşleştirme verisi görünürdür.
`isVisible:false` temel GC-03 wagon verisinde desteklenmeyen yapılandırmadır;
özel gizleme/seçim/açılma davranışı icat edilmez. Gemi ipuçları ayrı kalır.

Her yükün en fazla bir doğrudan engelleyicisi vardır. Bir engelleyici birden çok
yükü engelleyebilir. Çoklu bloker politikası açık olduğundan bir yüke iki farklı
bloker verilmesi reddedilir. Kendine, bilinmeyen veya başka vagon/tren yüküne
referans, yinelenen ilişki ve döngü açık hata üretir; sessiz düzeltme yapılmaz.

İsteğe bağlı anchor ve layer yan yana/üst üste başlangıç düzenini taşır.
Grid verilmişse anchor sınır içinde olmalıdır. Çarpışma/footprint/döndürme
simülasyonu yoktur; mantıksal engel yalnızca bölümün doğrudan ilişkisinden gelir.

`Train.initial` yeni başlangıç için aktif ve kaldırma geçmişi olmayan wagon
tanımlarını alır; politikaya göre ilk N veya bütün vagonları aktive eder.
`Train` snapshot constructor'ı yaşam durumunu doğrular: sıralı akışta gelmemişler
son ek, aktif sayısı yapılandırılmış üst sınır içinde, ayrılmış vagonlar boştur.
Boş yeni aktive edilmiş vagon sonraki açık akış adımında işlenir; özyinelemeli
otomatik atlama yoktur. Boş tren ve mevcut verinin sonlanması desteklenir.

`removedCargoIds` yalnızca aynı yükün ikinci kaldırılmasını ayıran kimlik makbuzudur;
canlı üyelikle çakışamaz, henüz gelmemiş vagonda bulunamaz ve başka vagonun
canlı/kaldırılmış kaydıyla tekrar edemez. Tam oyun geçmişi veya global konum değildir.

Sorgu sırası tren listesi→vagon listesi→yük listesidir. Kalan adet/birimler tüm
henüz kaldırılmamış vagon yüklerini, aktif adet yalnızca aktif vagonları kapsar.
Hacim için yeni fiziksel formül veya Endless üretim eşiği atanmaz.

## GC-04 filo snapshot sözleşmesi

Aktif/kuyruk/ayrılmış gemi ID'leri bütün filo içinde benzersizdir. Yüklü cargo
ID'leri tekrarlanamaz, aynı boyut ID'sinin tanımı tüm yaşam döngüsünde tutarlıdır.
Nokta ve gemi ID'si ayrı kavramlardır; keyfi bölüm kimlikleri kullanılabilir.
Journey kuyruğu önceden tanımlıdır; gelecekte üretici geçerli tanımları `enqueue`
ile ekleyebilir. Endless üreticisi yoktur.

Ayrılan gemi tam yük manifestiyle `departedShips` ve işlem sonucunda korunur.
FIFO başı aynı noktaya hemen gelir; cargo replacement'a aktarılmaz. Toplu işlem
başlangıç hazırlarını ID sırasıyla işler; yeni geleni aynı çağrıda işlemez.
Kuyruk biterse nokta boş kalır; sonuç bir kazanma/kaybetme kararı içermez.
Bu veri henüz oyun kaydı/JSON serializer veya undo geçmişi değildir.

## Henüz şeması/algoritması olmayanlar

İki onaylı vagon politikası uygulanır; daha ileri tren/yük üretim düzeni açık kalır.
GS01 hedef sonuçları, üç nokta/FIFO ve DP04 değişimi uygulandı. GC-05 GS02/GS03
depo uygunluğu, DP01/DP02 LIFO komutları ve dört atomik taşıma yolunu uygular. Rezervasyonlar;
GC-06 AND/OR ifadelerini ve güvenli ipucu referanslarını uygular; tam yardım sistemi,
bağlı grup komutları;
Cargo Balance'ın otomatik yükleme yaklaşımı; dönüşüm tarifi/orijinal kökeni;
Journey/Endless kayıt ve hedef verileri henüz tam bölüm şemasına dönüştürülmez.
Gizli özellikler yine başlangıçta belirlenir. Ücretli yardımsız çözülebilirlik ve
çözücü zaman aşımının bilinmeyen sonuç olması korunur.

## GC-05 bütünleşik veri ve işlem sözleşmesi

Konum türleri aktif/gelmemiş vagon, depo, aktif/ayrılmış gemidir. GC-04'ün önceden
yüklü kuyruk gemileri de `queuedShip` olarak sorgulanabilir; taşıma kaynağı/hedefi
değildir, kimlik kontrolünden kaçamaz. Yerelleştirilmiş mesajlar domain verisi değildir.

Tüm canlı cargo ID'leri (ayrılmış manifest dahil) benzersiz, bütün CargoSize ID
tanımları tutarlı olmalıdır. `removedCargoIds` canlı üyelik değildir; makbuzdaki
cargo nesnesi başka bir gerçek sahipte korunmalıdır. Kaynak vagon metadatası
verilmişse makbuzun kaynağıyla çelişemez. Normal taşıma cargo nesnesini ve toplam
ID kümesini korur. Dönüşüm/kimlik üretimi ve kalıcı kayıt serializer'ı yoktur.

`CargoDestination.ship` isteğe bağlı ship ID; `storage` mevcut depo ID'si taşır.
`wagon` hedefi yasak yolu açıkça reddetmek için temsil edilebilir. Kaynak kimliği
ve aktiflik her komutta güncel üyelikle yeniden doğrulanır; eski seçenek listesi
yetki sayılmaz. LIFO dışı çıkarma ve aynı konuma tekrar taşıma reddedilir.

Grup üyeliği için `CargoGroupCheck` güvenilir dış veriyi `independent/linked/unknown`
olarak raporlar; eksik checker unknown'dur. Tekli komut linked üyeyi taşımaz;
unknown değerlendirmeyi tamamlanmamış bırakır. Feature ID'leri için örtük grup
adı/varsayılanı seçilmez. Geri taşıma başlangıç hakkı zorunlu bölüm girdisidir,
sabit üretim sayısı yoktur. Hak yalnız başarılı gemi-depo işleminde azalır.

`CargoMoveOptions` salt okunur sonuçtur; sorgu depo onayı, tur veya hamle değildir.
`CargoTransferResult` yalnız atomik commit için `isExecuted` bildirir; actual
before/after, akış olayları ve undo engelini korur. Hedef aşımı politikası açık
kalır; GC-06 matching ve GC-07 normal taşıma tur/hamle sayımı uygulanmıştır.

## GC-06 kural veri sözleşmesi

Katalogda sağlanmış bütün cargo kimlikleri tanımlı olmalıdır: renk, kategori,
kavram, ek özellikler ve boyut. Eksik bir alan yalnız kural onu gerektiriyorsa
`incomplete` olur. Tanımlı fakat koşula uymayan değer `notMatched`; tanımsız
değer/ref `invalid` olur. Boş gemi kural listesi `missingConfiguration`, çoklu
referansta eksik ilişki `missingCombination` sonucudur; örtük kabul yoktur.

WeightMatch `num`, CapacityUnitsMatch `int` alt/üst sınır alır. Her iki uç dahil;
aynı uçlar eşitliktir, tek uç alt/üst sınırdır. En az bir uç zorunlu, uçlar sonlu
ve negatif olmayan, minimum≤maximum olmalıdır. String coercion veya desteklenmeyen
dinamik özellik türü yoktur. Fiziksel gemi toplam sınırları ayrıca korunur.

Anlamsal bağlantılar kimlik tabanlı, açık ve yönlüdür. Örneğin testte apple→fruit
tanımlanması fruit→apple, apple→thing veya apple→apple ilişkisi üretmez. Türkçe ve
İngilizce etiketler presentation verisidir; eşleştirme aynı kavram ID'siyle yapılır.
Üretim sözlüğü, kelime tahmini, çevrimiçi servis veya embedding yoktur.

CombinedMatch iç içe all/any çocuklar taşır, boş olamaz. Geçersiz/belirsiz dal
diğer dalın eşleşmesi/uyuşmazlığıyla maskelenmez; tamamlanmamış sonuç kesin depo
izni değildir. İfadeler değişmez ağaç/paylaşılan alt ağaçlardır; kural kodu/script değildir.

Gizlilik gerçek ifadeden ayrı `visibility` bilgisidir. Oyuncu için `ShipMatchingView`
sadece visible ifadeleri ve izinli hint kimliklerini, `CargoMatchPlayerResult`
sadece sonuç durumunu ve hint kimliklerini taşır. Raw katalog/gemi kuralı veya
dahili tanı bu görünüm yerine gönderilmez. Sabit kullanıcı metni yoktur.

## GC-13A Cargo Balance Core sözleşmesi

`Ship(cargoBalance: configuration)` tek gemide, `GameConfiguration(cargoBalance:
configuration)` bölümün başlangıç filosundaki bütün gemilerde (kuyruk ve ayrılmış
manifestler dahil) dengeyi etkinleştirir. Gemiye özel yapılandırma bölüm
varsayılanından önce gelir. İkisi de yoksa eski davranış ve snapshot korunur.

`CargoBalanceConfiguration` açık `loadingOrder`, `frontRearTolerance` ve
`leftRightTolerance` ister; üretim varsayılanı yoktur. Sıra dört `CargoRegion`
değerinin (`frontLeft`, `frontRight`, `rearLeft`, `rearRight`) her birini tam bir
kez içermelidir. Toleranslar konteyner ağırlıklarıyla aynı birimde, sonlu ve sıfır
veya pozitif mutlak farklardır; eşitlik geçerlidir. Eksik/tekrarlı bölgeler ve
negatif/NaN/sonsuz toleranslar reddedilir.

Her yeni konteyner, boyutundan bağımsız olarak döngünün sıradaki bölgesine atanır;
dört konteynerden sonra döngü tekrar eder. Başlangıç yüklerinde manifest sırası
kullanılır. `Ship.balance` konteyner ID → bölge atamalarını, sonraki sıra sayacını
ve manifestten hesaplanan bölge ağırlıklarını değişmez snapshot olarak taşır.
Sol=ön sol+arka sol; sağ=ön sağ+arka sağ; ön=ön sol+ön sağ;
arka=arka sol+arka sağ. İki eksen farkı kendi toleransına ayrı ayrı uymalıdır.
Toplam gemi ağırlığı ve kapasite sınırları bu koşuldan bağımsızdır.

Oyuncu normal konteyneri gemiye gönderir; manuel bölge seçimi ve otomatik yeniden
düzenleme yoktur. Mevcut yüklerin bölgeleri korunur. Geçerli yükleme geçici olarak
dengesiz kalabilir; hedef kapasiteye ulaşmak tek başına ayrılmaya yetmez.
`ShipReadinessIssue.cargoUnbalanced` ayrılmayı engeller; ek ayrılma callback'i bu
koşulu geçersiz kılamaz. Normal undo/checkpoint önceki atamaları, ağırlıkları ve
sıradaki yükleme konumunu birlikte geri getirir; FIFO ve ayrılan manifest korunur.

Cargo Balance etkin filolarda Consequence durumu reddedilir. Denge etkin gemiden geri taşıma
`CargoTransferIssue.cargoBalanceUnsupported` ile snapshot değiştirmeden reddedilir.
Bu sınırlamalar denge kapalı normal bölümlere uygulanmaz. Birleşik alan davranışı,
gelişmiş geri taşıma, mobil göstergeler ve eğilme animasyonları, oynanabilir denge
bölümü ve üretim toleransları sonraki aşamalara bırakılır.

### GC-13B.1 rezervasyon ve grup sözleşmesi

Denge ile Future Move birlikte etkinse `FutureMoveConfiguration` içinde
`balanceReservationOrder: CargoBalanceReservationOrder.issueSequence` açıkça
seçilmelidir; eksikse `cargoBalanceReservationPolicyRequired` ile reddedilir.
Bu politika geminin `loadingOrder` döngüsünü kullanır. Yeni yükleme/rezervasyon,
gemiye daha önce ayrılmış en büyük konumdan sonra gelir; iptal ve başarısızlık
canlı ağırlık/kapasite/bölge rezervasyonlarını kaldırır fakat tüketilmiş konumu
yeniden kullanmaz. Bekleyen atamalar kaydırılmaz. Farklı gecikmeler nedeniyle
tamamlanma sırası değişse bile konteyner kendi rezerve bölgesine yüklenir.
Normal yükler de bekleyen ve geçmişte tüketilen konumları atlar.

`PendingCargoMember.balanceReservation` konteyner kimliğine bağlı bölge ve sıra
konumunu taşır; kaynak konteyner hâlâ ilk sahibindedir. `Ship.balance` yalnız
gerçek yükleri içerir. `FutureMoveState.projectedBalance(ship)` gerçek ağırlıklara
yalnız pending üyelerin ağırlıklarını ekleyen değişmez tahmindir; canlı bölge
atamaları `reservations` alanında bulunur. Tamamlanan/iptal edilen/başarısız yükler
bu tahminde yeniden sayılmaz. Tahmin, ayrılmada gerçek dengenin yerine geçmez.

Linked Cargo iki/üç üyeyi mevcut ordinal konteyner ID sırasıyla dağıtır; her gemi
kendi döngüsünden ilerler. Oyuncu yalnız hedef gemi dağılımını seçer; bölge seçmez.
Kapasite/ağırlık kabulü diğer bekleyen rezervasyonları ve bütün grubun toplamını
dikkate alır. Toleranslar GC-13A'daki gibi ayrılma şartıdır; geçici dengesiz yükleme
ve rezervasyon engellenmez, yeniden düzenleme yapılmaz. Grubun bütün yükleri
başarmadan ayrılma çalışmaz; herhangi bir üye reddedilirse kaynak/manifest/bölge
değişikliklerinin tamamı geri alınır. Gecikmeli grup tek ledger işlemi olarak
atomik rezerve edilir, iptal edilir ve tamamlanır. Bekleyen üyelerin hedef gemileri
ayrılamaz; turdaki tamamlanmalar bitince mevcut nokta sırası/FIFO uygulanır.

GC-10'un T+1+D tamamlanma ve açık iptal maliyeti sözleşmesi değişmez. Pending
işlemlerde undo/checkpoint engeli ve gelecek hamle bariyeri korunur; bunları geri
sarma politikası icat edilmez. Normal grup hamleleri ve bariyer sonrasındaki
normal hamleler mevcut undo/checkpoint kurallarıyla bütün atamaları geri yükler.
GC-12 grup maliyeti, grup depo/geri alma ve diğer açık ürün politikaları korunur.

## GC-07 oturum verisi sözleşmesi

GameConfiguration mevcut CargoTransferState'i başlangıç otoritesi olarak alır;
gemi/depo/vagon veya hak tanımları ikinci konumda kopyalanmaz. Bu transfer zaten
global kimlik/konum tutarlılığını doğrular. Başlangıç matching referansları,
çoklu kural ilişkisi, sağlanmış cargo katalog ID'leri ve gemi manifestinin kabulü
GC-06 doğrulayıcılarıyla kontrol edilir. Eksik grup checker'ı bağımsızlık kanıtı
sayılmaz; ilgili sorgu/komut incomplete kalır. Ek ayrılma politikası sahte geçilmez.

GameState.initial ready, turn=0, movesUsed=0, version=0 kurar. Sınırsız oyunda
movesRemaining null; sınırlıda pozitif moveLimit−movesUsed'dır. Ardıl GameState
yalnız GameEngine ile oluşturulur; dışarıdan sayaç/konum copyWith yoktur. Tam
JSON/oturum restore/replay formatı ve içerik yükleyicisi bu sözleşmenin parçası değildir.

Start/Pause/Resume bir sürüm tüketir; tur/hamle tüketmez. Başarılı TransferCargo
bir hamle, bir tur, bir sürüm ilerletir. Otomatik gemi/vagon değişimleri aynı
commit içindedir. Ret/seçim/onay bekleme veya query aynı state ve sürümü korur.
Beklenen oturum/sürüm uyuşmazlığı transferi çalıştırmadan reddedilir; token yoksa
güncel kaynak/hedef doğrulaması yine yapılır. Hamle tükenmesi nihai sonuç değildir.

GameQueries query'leri state'i değiştirmez. Oyuncuya `GamePlayerView`/`GameShipView`,
`GameSelection` hedef kimlikleri ve GC-06 güvenli ipucu sonucu sunulur. Bu görünümler
raw Ship, gizli condition ID'si veya matching kataloğu içermez. Detaylı domain
transfer sonucu güvenilir orkestrasyon kaydıdır; oyuncu query'si yerine kullanılmaz.

Gelecekteki yoğun arena için cargo adedi veya kat sayısına yeni düşük sınır
konmadı. Çoklu doğrudan bloker ve özel gizli yük hâlâ desteklenmez; tasarım/geliştirme
ihtiyacı korunur. Görsel örnek sayıları üretim verisi limitleri değildir.
