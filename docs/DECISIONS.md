# Sail & Solve — Karar kaydı

## GC-34 security decisions (2026-12-05)

Preserve original financial UUIDs and immutable receipts while separating a nullable Auth owner through private financial subjects. Use an explicit held/approved/closed lifecycle, signed recent authentication proof, immediate personal cloud/rank cleanup and session revocation; never silently discard financial rights. Allow only locked pre-closure IAP settlement and explicit frozen-price compensation for unused hints. Operator/legal review remains mandatory; pseudonymization is not anonymity. Safe exact archive metadata changes active admission accounting without deleting canonical provider/ledger evidence. Keep physical storage and lifetime receipt ceilings explicit. Use aggregate I/O deadlines, owner-first shared budgets and bounded privacy-aware logs. Native legacy session/PKCE storage migrates through existing secure storage with no plaintext fallback; Web remains a separate trust boundary. Recovery starts quarantined and requires external reconciliation before release. Local DPAPI restore evidence does not establish portable disaster recovery. See [GC-34 report](GC34_SECURITY_DATA_PROTECTION.md).

## GC-32 / GC-33 decisions (2026-12-04)

Retain harbor-credit as one currency with separate personal and server-development provenance. No offline/cloud-to-server conversion. Use locked relational accounts, immutable policy/ledger rows, exact provider/operation identities, frozen intents and fail-closed fulfillment capacity. Prepare real Core hints before unique server entitlement consumption; retain owner-bound pending recovery outside cloud snapshots. Require explicit profile linking/cloud baseline, fence account/SDK/confirm changes and protect pending hints from reset/rebinding. Keep all live providers unavailable; fixture roots/routes never enter the production router/image. Apple verification is explicitly blocked, and paid-account deletion requires retention/refund review. Full evidence and production blockers: [store/monetization report](GC32_GC33_STORE_MONETIZATION.md).

## GC-29-GC-31 decisions (2026-12-04)

Use Supabase Auth/PostgreSQL with default-deny private tables and narrowly granted owner/service RPCs; verify Auth/session before API authorization. Keep private offline economy separate from verified scores. Preserve exact checkpoint serialization and receipts; use CAS and explicit backup/restore rather than merging balances. Ranked is a finite, ordinary-mechanic 12-cargo beta with real shared Dart Core replay, no clock/help/rewards, bounded transcript/CPU/DB leases and stateless Docker persistence. Preserve 4096 claim and 256 cloud-operation ceilings fail-closed until safe exact archival is proven. See [implementation, security and resource decisions](GC29_GC31_AUTH_SYNC_LEADERBOARD.md). No hosted deployment or GC-32 work.

## Final Core update (2026-12-03)

Use exact state keys and honest bounded search outcomes. Generator accepts only replay-proved candidates. Compaction is an explicit rewind barrier; archive only safe settled components with compatible providers, retaining opaque history-dependent policies.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Use explicit refill/resume rewind barriers and preserve spent assistance. Keep exact archives with a 20,000-record development ceiling until verified compaction exists. Production difficulty, assistance budgets and star thresholds remain undecided.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Implemented choices and open product decisions

Implemented technical policy: sequential stable-ID unlocks; exact level-version
completion; retained removed/old results; winning replay best moves/time; terminal
configuration/session capabilities; serialized idempotent owner/epoch-bound local
writes; failed-write retry before next; no unfinished-session persistence. Guest
and local namespaces do not transfer progress automatically. Unknown future schemas
and corrupt records are retained/blocked, not silently reset. No device-durability
or tamper-resistance claim is made for local JSON.

The starter's explicit development clock is inclusive at the deadline, excludes
animations, pauses in background, freezes pending work on expiry and preserves
spent time on undo/checkpoint. This is not a global production timer default.
Eight verified development levels in two ports prove all mechanics and navigation.

Still open: production catalog/port counts, difficulty curve, grouping and alternate
unlock rules, changed-content credit migration, production time/animation policies,
star/scoring/economy, recipe/balance policy tuning, cloud merge and account linking.
No mandatory stars, economy, new graphics or live snapshot saves were added.
GC-16 remains unstarted; GC-15 contracts are available for later work without an
Endless implementation or a promised shared timer behavior.

## GC-14 - Implemented technical decisions and open policies

Implemented choices: simultaneous read-only ingredient selection; bounded visible
station output ownership; capacity measured in capacity units; station-local finite
rights with strictly positive per-recipe costs; complete property redefinition;
new identities for all transformation outputs including Convert; version/sequence
based IDs in a reserved namespace; immutable validated lineage/root indexes; explicit
preserveSpentRights rewind; explicit immediate transport for generated output.

Supported whole-group behavior is a wagon-only Merge that consumes every member
and explicitly ends membership. The historical group/recipe relationship remains
in the operation record. No new output groups are inferred. Active/departed ship
inputs, direct ship outputs, cross-area mixed ingredients, cross-station bay inputs,
station ingredient holding/queues, generated-output delays, delayed transformation,
group depot/retrieval/cross-area transfer and implicit refunds remain closed.

Open product decisions: production recipes, station locations/artwork/capacities,
right scopes/economy, costs and order beyond supported explicit policies; alternate
output destinations, output delay/new-group behavior and alternate rewind refunds.
Existing GC-10/12 unresolved policies and GC-13 production tolerances remain open.
GC-15 is now implemented above; GC-16 and later engines are not started. Earlier scope statements are historical.

## GC-13B.2 - Current integration decisions (supersedes older scope notes)

Explicit `CargoBalanceVacancyPolicy.continueSequence` is the supported development
removal policy: retain surviving assignments and consume vacancies. It has no
production default. Missing policy denies retrieval as incomplete. Existing
`issueSequence` reservations stay stable across removals and reloads.

Consequence uses the global fleet's one balance state per ship. Holding points do
not contribute actual ship weight; delayed approved releases only add reservations.
All previously approved individual/group load routes reuse central validation.

Open production decisions: tolerance/weight units and loading cycle; intermediate
imbalance admission; alternate vacancy reuse; group depot/retrieval/cross-area
transfer; delayed direct area transfer; GC-10/12 undo/economy policies; partial last
ship completion and target overshoot. No implicit policy was added for these paths.
GC-14 Transformation and GC-18 solving/search are outside this change.

## GC-12 — Linked Cargo ve atomik grup transferi

GC-12: 2–3 üyeli referans modeli; bütün üyelerde erişim; deterministik tam dağılım seçimi; atomik publication; mevcut matching ve flow motorlarının yeniden kullanımı. Bir grubun gecikmeli emri tek pending slot, tek sequence, ortak vade ve bütün üyelere rezervasyon/kilit kullanır. T turundaki emir T+1'e ilerler, vade T+1+D'dir. Açık ortak gecikme veya eşit üye gecikmesi gerekir.

Açık ürün kararları: grup depo kullanımı, geri alma ve alanlar arası bütün grup aktarımı; üretim hamle/tur maliyetleri ve farklı üye gecikmelerinin ürün politikası. Bunlar tamamlanmış özellik değildir. Güvenli ret/incomplete korunur. Cargo Balance/Transformation ve solver kapsam dışıdır.

## GC-11 — Kesin kurallar ve açık kalan politikalar

İki alan, tek/çift yön, global en fazla üç aktif gemi, bölüm bağlantıları ve
sınırsız transfer noktası kapasitesi korunur. Sınırsız bekletmenin depo/zorluk
riskini azaltmak için ücret, hak veya süre sınırı eklenmedi.

| Konu | GC-11 uygulaması / ürün sınırı |
| --- | --- |
| Geçiş maliyeti | cost.consumeMove/advanceTurn açık seçilir. Varsayılan üretim maliyeti yoktur. |
| Noktadan çıkarma | releaseCost, any/fifo/lifo sıra ve shipOnly/shipOrStorage hedefi açıkça istenir. Genel ürün varsayımı değildir. |
| Doğrudan varış | Açık selectedShip + komutta gemi ID'si desteklenir; noktada bekleme yoktur. Diğer varış biçimleri açık kalır. |
| Ortak depo bağlamı | Aynı gerçek LIFO sahibi; hangi alan üzerinden kullanıldığı komutta seçilir. |
| Gecikmeli alan geçişi | Ürün kararı açık, uygulanmadı. Future Move normal gemiye gönderim olarak çalışır; kilitli cargo geçiş yapamaz. |
| Maliyet çakışması | GC-10'un 1 hamle/1 tur sözleşmesine uymayan gecikmeli nokta çıkarma güvenle reddedilir; yeni zaman politikası uydurulmaz. |
| Undo | Açık maliyetli normal geçişler GC-08 snapshot geçmişindedir. Gemi ayrılması ve GC-10 pending bariyerleri geçilemez. Future Move nihai rewind kararı açık kalır. |
| Yerleşim | Mevcut aynı-vagon çoklu engelleyici korunur; alanlar/vagonlar arası fiziksel engel genişletilmedi. |

GC-12 Linked Cargo, Balance, Transformation, üretim bölümleri ve solver başlanmadı.

## GC-10 — Teknik sözleşme ve açık ürün kararları

OPEN-05/OPEN-06'nın aşağıdaki uygulama sınırları üretim politikası değildir:

| Konu | GC-10 sözleşmesi / açık kalan sınır |
| --- | --- |
| Tur | Komut T→T+1; D gecikmesi T+1+D sonunda. D=1 kendisini tamamlamaz. |
| Aynı vade | Vade, sonra oluşturma sıra numarası artan. Saat/rastgelelik yok. |
| Eşzamanlı ayrılma | Turun yüklemeleri sonrası tek ShipFlow; mevcut nokta ID sırası ve FIFO korunur. |
| Limit | Her bekleme turu hamle tüketir; sıçrama limitte durur. O turun tamamlanmaları önce değerlendirilir. |
| İptal maliyeti | Ürün kararı açık. Açık true/false yoksa ret; geliştirme örneği true kullanır. Bir tur ve iptal hakkı tüketimi kesindir. |
| Undo/checkpoint | Nihai Future Move rewind politikası açık. Beklerken kapalı; Future Move değişim sınırı geçilemez. Sonraki normal undo hak çoğaltamaz. |
| Hedef aşımı | Mevcut requiresPolicy korunur; gerçek + rezerve hedefi aşacaksa kesin kabul verilmez. |
| LIFO kaynağı | Bekleyen depo üstünü örtecek push güvenle reddedilir; keyfi pop eklenmez. |
| Tamamlanma hatası | Atomik ret kaynakta yükü korur. failed kaydı/olayı kilit/rezervasyonu serbest bırakır; yeniden gönderim yeni kimlik alır. |
| Üretim değerleri | Gecikmeler, eşzamanlı sınır, iptal hak/maliyeti atanmadı; örnek sayıları test verisidir. |

GC-11/12/13/14, vagonlar arası engelleyici genişlemesi ve kalıcı kayıt başlanmadı.

## Güncel karar — PRO-02

PRO-02.01–PRO-02.11: tek yoğun arena, aynı vagonda çoklu doğrudan engelleyici,
doğrulanmış görsel metadata, sürükle-bırak ve kompakt oyun HUD'u uygulandı.
GC-03'ün tek-bloker teknik sınırı replaced/superseded durumundadır; mevcut
blockedBy kümesi ve CargoRemoval akışı kullanılır. Eski enum değeri uyumluluk
için kalır fakat çoklu bloker reddi üretilmez.

Birincil etkileşim kısa basılı tutma + geçerli gemiye bırakmadır. Dokunma,
otomatik/çoklu hedef ve erişilebilir yük listesi alternatifi kalır. Kamera ile
yakınlaştırma/pan oyun durumu değildir. Görsel footprint, yükseklik, yönelim ve
çizim sırası kapasite/erişimi belirlemez. İlişkisiz görsel örtüşme reddedilir;
vagonlar arası fiziksel bloklama açık karardır ve uygulanmış sayılmaz.

Normal depo bırakması açık onay ister. LIFO, retrieval ve undo hakları, tam
matching, kapasite/ağırlık, üç dock, FIFO/ayrılma manifesti ve GC-09 sonuçları
korunur. UI bekleyen drop rezervasyon/Future Move değildir. Eski session/version
ve yinelenmiş drop/animasyon yeni duruma uygulanamaz.

Üç geliştirme örneği (12/24/36 yük) 12/24/36 gerçek komutta kazanılır; zorluk
yalnız adette değil zincir/dallanma/katman farkındadır. PRO-01 32 yük ve 33 hamle
ile korunur. Nihai sprite, çoklu-vagon fizik, checkpoint ekonomisi, son eksik
gemi, Journey/Endless kalıcılık/bitiş, yardım/ödül ve GC-10–GC-14 kararları açık
kalır; hiçbir gelecek mekanik başlatılmadı. Yeni bağımlılık/SDK değişikliği yoktur.

## GC-09 tarihsel karar

GC-09.01–GC-09.12 merkezi sonuç, anlık yasal hamle ve kurtarma değerlendirmesini
uygular. Journey kazanması, bütün başlangıç kimliklerinin ayrılmış manifestlerde
olması ve varsa ek hedeflerin doğrulanmasıdır. Aktif gemi yükü kalan yükün
alt metriğidir; boş vagon/kuyruk veya kaybolmuş konteyner tamamlanma değildir.

Kesin kaybetme yalnız normal hamle/kurtarma/devam ihtimali bulunmadığı kesin
Journey durumunda veya tamamlanmamış kesin hamle tükenmesinde oluşur.
Eksik matching/grup/ayrılma veya açık politika belirsizdir. Son hamlede kazanma
önceliklidir. Gerçek undo geçmişi ve tam yetkilendirilmiş checkpoint hesaba katılır;
sadece pozitif hak veya yapısal uygunluk yeterli değildir. Sonuç motoru saf
checkpoint authorize kontrolünü çalıştırır; GC-08 yapısal query sözleşmesi korunur.

Terminal won/lost dondurulur; bütün komutlar reddedilir. Yeniden başlatma,
terminal checkpoint dönüşü veya otomatik ödül verilmedi. Ready/paused ayrı yaşam
durumlarıdır. Yeni report/enum API'leri gizli kabul verisini göstermez.

Açık kalanlar: son eksik dolmuş gemi, boş başlangıç hedefi, hedef aşımı, Balance,
çoklu bloker, checkpoint ekonomisi, geri taşıma iadesi, Future Move sırası,
Journey süreleri, Endless bitiş/üretim politikaları, yardım/XP/puan/yıldız/ödüller.
OutcomeContinuationCheck gelecekte bekleyen işlem veya açık yardım sinyalini
taşıyabilir; hiçbir mekanik taklit edilmedi. Transformation lineage üretilmedi;
envanter kimlikleri mevcut tek durum modelinde ileride genişletilebilir.
İlk prototip sonuç/hamle/kurtarma API'leri hazırdır. GC-10 ve görsel oyun sahnesi
başlatılmadı.

## GC-08 ve önceki aşamaların tarihsel kaydı

## Güncel karar — GC-08

GC-08.01–GC-08.12 normal undo, paylaşımlı değişmez geçmiş, ayrılma engeli ve
güvenli checkpoint temelini uygular. Aşağıdaki önceki kayıtlar tarihseldir.

- Snapshot mevcut GameState/CargoTransferState; sabit yapılandırma paylaşılır.
  Undo güncel hak -1, snapshot hamle/tur ve güncel version +1 üretir.
  Yapılandırmada hak verilmemişse undoLimit 0; negatif değer reddedilir.
- Ayrılma bütün işlemi ve öncesini kapatır. Geçmiş/checkpoint temizlenir;
  sonraki normal hamleler geri alınabilir, ayrılmış manifest/FIFO korunur.
- Geri taşıma iadesi açık: güvenli koruma güncel/snapshot minimumudur; tüketilmiş
  hak artırılmaz. Nihai ekonomi belirlenmedi.
- Checkpoint varsayılan kapalı; Journey, açık sonlu restoreLimit ve saf authorize
  gerekir. Yalnız yayımlanmış tek kullanımlı yetki, aynı gerçek oturum/
  yapılandırma ve mevcut geçmişteki ata kabul edilir. No-op/terk edilmiş dal ret.
- Entegrasyon açık maliyet sağlar; normal undo haklarını aşan indirimli restore
  güvenlik nedeniyle reddedilir. Nihai checkpoint fiyatı belirlenmedi.
- Yeni üç komut sürüm ister; ilk restorasyondan sonra TransferCargo da ister.
  Query callback çalıştırmaz; execute bir kez yetkilendirir. Ret aynı state'i korur.

Açık kararlar: checkpoint sıklığı, otomatik/manuel oluşturma, nihai kullanım ve
undo ekonomisi, ayrılan gemilerin gelecekteki checkpoint politikası, Journey
kalıcı ilerleme ve süre/hamle sınırları ilişkisi. Güvenlik korumaları bu ürün
kararlarının yerine geçmez. Kalıcı kayıt eklenmedi. Future Move/Consequence/
Linked/Balance/Transformation politikaları ve çoklu bloker ihtiyacı açık kalır.
GC-09 için sayaçlar, cargo konumları, manifest ve restore olayları hazırdır;
kazanma/kaybetme uygulanmadı ve GC-09 başlatılmadı.

## Güncel karar — GC-07

GC-07.01–GC-07.12 kapsamında merkezi değişmez oturum, komut işleme, normal
hamle/tur ve oyuncu sorguları uygulandı. Önceki aşama kayıtları aşağıda korunur.

| Konu | Uygulanan sözleşme |
| --- | --- |
| Tek durum otoritesi | GameState mevcut CargoTransferState'i doğrudan içerir; gemi/depo/vagon/haklar kopyalanmaz. GameEngine normal ardıl state'i üretir. |
| Başlangıç verisi | GameConfiguration mod, ID, mevcut başlangıç, matching ve opsiyonel pozitif hamle sınırını doğrular. Mevcut katalog doğrulama kontrolleri yeniden kullanılır. |
| Komut/query ayrımı | GameQueries salt okunur. TransferCargo eski komutu sarar; seçim veya depo onayı beklemek gerçekleşmiş hamle değildir. |
| Normal tüketim | Başarılı dört taşıma yolu bir hamle ve bir tur ilerletir; geri taşıma ayrıca kendi hakkını tüketir. Otomatik akış ikinci hamle değildir. |
| Yaşam döngüsü | Ready→Start→active, active→Pause→paused, paused→Resume→active. Paused query serbest, taşıma reddedilir. Yaşam komutları tur/hamle tüketmez. |
| Sürüm | Her başarılı durum değişimi +1; başlangıç 0, start 1, ilk transfer 2. Ret/query/seçim/onay bekleme değiştirmez. Session ve opsiyonel expectedVersion kontrol edilir. |
| Hamle sınırı | Son izinli transfer tamamlanır, sonraki transfer reddedilir. Sınırsızda kalan hamle null. Tükenme win/lose değildir. |
| Sonuçlar | CargoTransferResult, manifest ve undo engeli korunur. Tek, değişmez, deterministik olay listesi; event bus veya ikinci akış çalıştırması yoktur. |
| Oyuncu görünümü | Merkezi query'ler GC-06 güvenli projeksiyonlarını kullanır; ham Ship/gizli kabul referansı sunmaz. Incomplete durumda kısmi adaylar kesin hedef gösterilmez. |

### Kapsam ve teknik sınırlar

Durum geçişi önce oturum/sürüm, yaşam durumu ve sınırı kontrol eder; mevcut atomik
transferin tüm domain doğrulamalarını kullanır. Başarıdan sonra sayaç/sürüm ve
olaylar birlikte yayınlanır. Hata aynı GameState'i ve bütün owners/hakları korur.
Sayaçlar tamsayıdır, saat/FPS/animasyon kullanılmaz; temsili taşma yeni işlem öncesi reddedilir.

GC-08 için eski snapshot ve ayrılma engeli, GC-09 için hamle/ilerleme sorguları
hazırdır; undo/sonuç motorları başlatılmadı. Future Move bekleme/iptal/rezervasyon,
checkpoint, Journey/Endless zaman/üretim, Cargo Balance ve hedef aşımı politikaları
bu normal işlem sırasıyla kesinleştirilmez. Doğrulanamayan grup bilgisi izin vermez.

Yoğun arena hedefinde çoklu doğrudan engelleyici ihtiyacı geleceğe kayıtlıdır;
mevcut tek bloker sınırı korunur. Yeni düşük cargo adedi/kat sınırı eklenmedi;
beş kat görsel örneği fiziksel kural değildir. GC-08 başlatılmadı.

## GC-06 tarihsel karar

GC-06.01–GC-06.10 kapsamında M01 renk, M02 kategori, M03 anlamsal kavram,
M04 özellik/boyut/ağırlık ve M05 birleşik kabul motoru uygulandı. Önceki aşama
kayıtları tarihsel olarak korunur; Sort Puzzle ve atomik taşıma kuralları değişmez.

| Konu | Uygulanan sözleşme |
| --- | --- |
| Veri otoritesi | Bölümce tanımlı MatchingCatalog kimlikleri/koşulları; üretim renk, kategori veya sözlük listesi sabitlenmez. |
| Anlamsal ilişki | Açık cargoConcept→targetConcept bağlantısı. Simetri, transitif kapanış veya refleksif kabul varsayılmaz; çevrimdışı ve dilden bağımsız ID'ler. |
| AND/OR | CombinedMatch boş olmayan iç içe all/any ifadeleridir. Çoklu Ship referansında acceptanceCombination açık verilmelidir; örtük liste semantiği yok. |
| Sayısal özellikler | Ağırlık num, boyut tüketimi int; negatif olmayan sonlu dahil sınırlar. Tek uç alt/üst, eşit uçlar eşitlik. Tip coercion ve epsilon yok. |
| Eksik/geçersiz veri | Normal uyuşmazlıktan ayrı incomplete/invalid durumları. Geçersiz katalog construction hatasıdır; eksik alan/katalog referansı asla pozitif kabul üretmez. |
| Birleşik güvenlik | Eksik/geçersiz değerlendirme başarılı OR veya başarısız AND ile gizlenmez; bütün gerekli veri doğrulanır. |
| Gizlilik | Koşul her zaman değerlendirilir; visible/hinted/hidden yalnız sunumu etkiler. Güvenli oyuncu projeksiyonları gizli ifade/ID/tanı taşımaz. |
| Entegrasyon | Engine.check mevcut CargoMatchingCheck'e doğrudan bağlanır; ShipTargets/ShipFlow/CargoTransfers sorgu ve komutları aynı motoru kullanır. |

### Entegrasyon ve sınırlar

`check`, matched→accepted, notMatched→rejected, incomplete/invalid→deferred
dönüştürür. Böylece eksik yapılandırma kesin noTarget veya depo izni oluşturmaz.
Ayrıntılı tanı ve izinli ipuçları `evaluate` sonucunda, oyuncu bilgisi `playerResult`
ve `playerView` projeksiyonlarındadır. Mevcut callback yalnız karar taşıma sözleşmesini
korur; ikinci paralel kabul/transfer motoru eklenmedi.

Kapasite, maksimum ağırlık, hedef aşımı politikası, LIFO, açık depo onayı, GS03,
FIFO, haklar ve bağlı grup güvenliği korunur. Matching grup bağımsızlığı veya
Cargo Balance/rezervasyon izni değildir. Geri taşıma normal depo yönlendirmesinden ayrıdır.

Hedef aşımı, Cargo Balance, Linked Cargo motoru, çoklu bloker/özel gizli yük,
Future Move ve üretim içerik listeleri açık/sonraki kapsam olarak kalır. GC-07
başlatılmadı. Görsel yön [GAME_DESIGN.md](GAME_DESIGN.md) içinde gelecek 2.5D
casual hedefi olarak kaydedildi; kat üst sınırı veya fiziksel kural oluşturulmadı.

## GC-05 tarihsel karar

GC-05.01–GC-05.15 dört temel taşıma yolunu atomik birleştirir. Önceki karar
kayıtları aşağıda tarihsel olarak korunur; Sort Puzzle temeli değişmez.

| Konu | Uygulanan karar |
| --- | --- |
| Yetkili taşıma sınırı | `CargoTransferState` mevcut TrainYard/ShipFleet/TemporaryStorage ve bölümce verilen geri taşıma hakkını birleştirir. Tam GameState/tur motoru değildir. |
| Konum ve bütünlük | Konum gerçek üyelikten türetilir; tüm yaşam durumları ve gelmemiş yükler cargo ID/size doğrulamasına dahildir. Başarılı işlem cargo nesnesini ve kimlik kümesini korur. |
| Kaynak makbuzları | Vagon kaldırma ID'si geçmiş kaydıdır, ikinci canlı konum değildir. Nesnesiz makbuz veya çelişen orijinal kaynak reddedilir; makbuz yük kaybını gizleyemez. |
| GS01 | Güncel hedefler tekli otomatik/çoklu seçim gerektiren sonuç verir. Komut kaynağı ve seçilmiş hedefi yeniden doğrular. |
| GS02 / GS03 | Normal vagon-depo yalnız tam değerlendirmede hiçbir hedef yoksa, kapasite yeterliyse ve açık oyuncu onayıyla mümkündür. Eksik değerlendirme depo izni değildir. |
| DP01 / DP02 | Yerel LIFO push/pop ve atomik taşıma uygulandı. Yalnız top çıkarılır; kapasite CargoSize birimleri, ağırlık sınırı yoktur. Ret doğrudan kaybetme değildir. |
| Geri taşıma | Aktif gemiden herhangi bir bağımsız cargo, yeterli depo ve hakla geri alınabilir. Başarı bir hak tüketir. GS03 normal yönlendirmesinden ayrı; undo değildir. |
| Linked Cargo güvenliği | Saf `CargoGroupCheck` güvenilir metadata üzerinden bağımsızlığı kanıtlar. Eksik/unknown sonuç işlem izni oluşturmaz; linked tekli taşıma/geri alma reddedilir. GC-12 motoru uygulanmadı. |
| Atomik akış | Kaynak/target, ilgili trenin vagon akışı, ShipFlow ayrılma/FIFO ve haklar tek final snapshot'tır. Ara ret özgün state'i korur, olay yayınlamaz. |

### GC-05 teknik sınırları

- Beklenen kaynak `CargoAddress` yalnız eski komutun yeniden doğrulanması içindir;
  mutable konum tablosu değildir. GC-04 yüklü kuyruk gemileri `queuedShip` ile
  kapsanır; seçilebilir kaynak veya hedef değildir.
- Geçerli gemi kabulünden sonra ek ayrılma koşulu eksik/ret olabilir; yükleme
  korunur, gemi ayrılmaz, hazır olma sonucu bildirilir. Bu durum kabulün eksik
  olmasından farklıdır; eksik matching veya hedef aşımı yükü hiç taşımaz.
- Başarılı gemi yüklemesi sonrası `departReady` tek ve sonlu bir adım olarak
  kullanılır. Sonradan gelen dolu gemi tekrar işlenmez, depo kendiliğinden boşalmaz.
- Sonuçlar query/seçim/depo onayı/ret ile gerçekleşmiş taşıma ayrımını korur;
  tur/hamle hesabı veya undo geçmişi üretmez. Ayrılmış manifest ve undo engeli korunur.
- Callback'ler saf/deterministik ve güvenilir veriyle çalışmalıdır. Varsayılan
  olarak her cargo bağımsız veya her gemi eşleşmiş sayılmaz. Test politikaları
  üretim matching/grup motoru olarak sunulmaz.

### Açık kalanlar

Hedef üstü/toplam içi kabul politikası GC-04'teki `requiresPolicy` sözleşmesiyle
açık kalır. GC-06 tam eşleştirme, GC-07 tur/hamle, GC-08 undo, GC-09 sonuçlar,
GC-10 rezervasyon ve GC-12 tam grup motoru başlatılmadı. Cargo Balance formülü,
özel gizli/çoklu bloker davranışları ve önceki çelişmeyen açık kararlar korunur.

## GC-04 tarihsel karar

Bu kayıt aşağıdaki GC-03/GC-02 kayıtlarını yalnız ilgili gemi maddelerinde
günceller; tarihsel kayıtlar korunur. Otomatik yüklemeli Sort Puzzle temeli değişmedi.

| Konu | GC-04 kod durumu |
| --- | --- |
| Sabit noktalar ve yaşam döngüsü | Tam üç benzersiz nokta; global en fazla üç aktif gemi. Kuyrukta/aktif/ayrılmış üyelikten türetilir, ayrı mutable durum yok. |
| GS01 | Tam doğrulanmış tek hedef otomatik; çok hedef oyuncu seçimi. Eksik kabul `incomplete`, kesin sıfır hedef `noTarget`. |
| Kapasite / tam kabul | `evaluateCapacity` fiziksel adaydır; `ShipTargets` checker olmadan, koşul listesi boş olsa da tam hedef ilan etmez. GC-06 motoru yoktur. |
| DP03 | Önceden tanımlı değişmez FIFO ve dış üreticiden geçerli tanım ekleme uygulandı; Endless üreticisi uygulanmadı. |
| DP04 | Geçerli ayrılmada FIFO başı aynı noktaya mantıksal olarak hemen gelir. Kuyruk yoksa nokta boş kalır. |
| GS02/GS03, DP01/DP02 | Onaylı depo kuralları; komutları/uygunluğu GC-05 ve global entegrasyona ait. `noTarget` depo izni değildir. |
| Ayrılma ve undo sınırı | Tam outgoing manifest korunur; sonuç `preventsUndo` bildirir. Undo motoru/geri çağırma komutu yok. |

### Teknik karşılaştırma ve işlem sınırı

- OPEN-13'ün nokta sırası karşılaştırması çözüldü: `EntityId.value.compareTo`
  kullanılır; harf duyarlı, locale bağımsız UTF-16 metin sırasıdır. Kimlik biçimi
  sabitlenmez; örneğin `10`, `2`'den önce gelir. Bölüm genelindeki farklı varlık
  türlerinin ortak ID ad alanı ayrı açık karardır. Bu sıra gemi hedef önceliği değildir.
- Yaşam döngüsünün tek otoritesi `ShipFleet` üyeliğidir. Aynı ship/cargo ID'si
  aktif/kuyruk/ayrılmış koleksiyonlarda tekrarlanamaz; boyut tanımları tutarlıdır.
  Nokta kimliği replacement boyunca korunur; ayrılmış kimlik normal akışta dönemez.
- Doluluk hedefi pozitif, toplamdan büyük olmayan `targetUnits` verisidir;
  verilmezse toplam kapasitedir. Eski toplam eşitliği varsayılan olarak korunur.
  Hedef üstü/toplam içi kabul politikası **açık**; kabul `requiresPolicy`, ayrılma
  değerlendirmesi `incomplete` olur. Sessiz `>=` veya kalıcı ret kuralı seçilmedi.
- `ShipPreview` yalnız kimlik ve kapasite verilerini sunar; gizli koşullar, ipuçları
  ve yüklü cargo özellikleri dışarı verilmez. Kuyruk sorgusu tüketmez.
- Toplu ayrılma işlem başlangıcındaki aktifleri bir kez değerlendirir; hazırları
  sabit nokta sırasıyla işler. Yeni gelen dolu gemi aynı çağrıda tekrar ayrılmaz.
  Kuyruğun sonlanması oyun sonucu değildir; tanımsız gemi üretilmez.
- Yapılandırılmış ek ayrılma koşulu checker olmadan tamamlanmış sayılmaz.
  Cargo Balance formülü ve Future Move rezervasyon etkisi hâlâ açıktır.
- Yerel kaynak ve hedef snapshot önerileri ayrıdır. GC-05 entegrasyonu bunları
  atomik birleştirecektir; UI, depo komutları veya global transfer eklenmedi.

### Açık kalan ürün ve teknik kararlar

Hedef aşımı politikası, üretim boyut/ağırlık tablosu ve sayısal hassasiyet,
Cargo Balance, rezervasyon/ayrılma ve undo sırası; çoklu bloker ve özel gizli
yük davranışları; bölüm genelindeki ID ad alanı ve önceki çelişmeyen açıklar
korunur. Tam eşleştirme, Journey/Endless sonuç/üretim motorları uygulanmadı.

## GC-03 tarihsel karar

Bu bölüm GC-02'nin açık kararlarını ilgili yerlerde supersede eder; geçmiş
kayıtlar aşağıda korunur. Sort Puzzle ve manuel gemi dizme yasağı değişmedi.

| Karar | Onaylanan tasarım | GC-03 kod durumu |
| --- | --- | --- |
| VG01 | Bölümde birden fazla tren; sayı veriden gelir. | TrainYard ile uygulandı. |
| VG02 | Başlangıçta tüm vagonlar veya yapılandırılmış aktif sayıyla sıralı akış. | Her trende bağımsız politika/yaşam durumu ve açık akış adımı uygulandı. |
| VG03 | Bölümce belirlenen yan yana/üst üste başlangıç düzeni. | İsteğe bağlı anchor/layer ve doğrudan ilişkiler taşınıyor; fizik simülasyonu yok. |
| VG04 | Engellenen yükün renk/kategori/eşleştirme özellikleri görünür. | Engel otomatik gizlemez; aktiflik ve doğrudan engel ayrı değerlendirilir. |
| VG05 | Doğrudan engelleyici kalkınca ilgili yük açılır; ilişkisiz yük/zincirin tamamı gerekmez. | Döngüsüz doğrudan grafik, sorgu ve kaynak snapshot'ı uygulandı. |
| VG06 | Engelli dokunuş taşımaz, veriyi/tur/hamleyi değiştirmez; engel bilgisi verir. | Aynı snapshot ve domain neden/bloker ID'leri döner; tur motoru yoktur. |
| GS01 | Tek uygun gemi otomatik; çok uygun gemide oyuncu seçer; uygunsuz hedef gösterilmez. | Tasarım onaylı; hedef yürütmesi bu görevde uygulanmadı. |
| GS02 | Uygun gemi yoksa depo seçeneği, otomatik depo taşıması yok. | Tasarım onaylı; GC-05/global taşıma işi. |
| GS03 | Uygun gemi varsa depoya gönderme yasak. | Tasarım onaylı; GC-05/global taşıma işi. |
| DP01 | Yalnız LIFO üstündeki uygun yük dokunarak gönderilir; yeni gemi otomatik boşaltmaz. | Tasarım onaylı; depo komutu uygulanmadı. |
| DP02 | Uygun gemi yok ve depo doluysa ret; tek ret doğrudan kaybetme değil. | Tasarım onaylı; global ilerleme/kaybetme motoru uygulanmadı. |
| DP03 | Journey gemi sırası önceden belirli, Endless deterministik üretilir. | Tasarım onaylı; FIFO/üretici uygulanmadı. |
| DP04 | Ayrılan geminin yerine yenisi mantıksal olarak hemen gelir; animasyon dışarıda. | Tasarım onaylı; GC-04 uygulanmadı. |

### GC-03 teknik seçimleri ve güvenli sınırlar

- Sahiplik ve sıralamanın tek otoritesi TrainYard→Train→Wagon listeleridir.
  Train ID ve wagon index yük/vagon üzerinde bağımsız değişen alanlar olarak tutulmaz;
  CargoSource ile türetilir. Verilmiş kaynak vagon metadatasının çelişkisi reddedilir.
- Eksik erişim bildirimi temel yük için görünür/engelsiz olarak tamamlanır;
  GC-02'nin bu konudaki belirsizlik kaydı VG04 temelinde replaced durumundadır.
- Çoklu doğrudan blokerin üretim politikası açık: şimdilik bir yükte en fazla
  tek doğrudan bloker; aksi unsupported hata. Bir bloker birden çok yükü kapatabilir.
- Özel gizli yük seçimi/açılması tanımlanmadığı için `isVisible:false` temel wagon
  snapshot'ında unsupported hatadır; sessizce görünür yapılmaz veya yeni gizli
  davranış uydurulmaz. Geminin gizli kabul koşulları bundan etkilenmez.
- Kimlik-only kaldırma makbuzları tekrarı ayırır; undo/turn/global konum motoru değildir.
- Kaynak kaldırma ve akış ayrı saf işlemlerdir. Yeni aktive edilen boş wagon aynı
  çağrıda özyinelemeli atlanmaz; sonraki açık akış adımına bırakılır. Sayı, saat,
  animasyon süresi, ekran sınırı veya yeni wagon üretimi dayatılmaz.
- Kalan tüketim birimi ölçüsü sunulur; fiziksel hacim, Endless eşik/üretim ve
  zorluk formülü tanımlanmaz. Gelecek hacim metriği ayrıca kesinleştirilebilir.

### Açık kalanlar

Çoklu bloker üretim politikası, özel gizli yük davranışları, ileri tren/yük geliş
düzeni, görsel düzen ayrıntıları, kesin boyut/ağırlık tablosu ve hassasiyet,
Cargo Balance, Future Move seçim/kilit/rezervasyon zamanlaması, Linked Cargo
etkileşimi/global bütünlüğü, dönüşüm/köken, undo/kontrol noktası sırası ve diğer
çelişmeyen önceki açık kararlar korunur. Gemi seçimi ve depo yönlendirmesi artık
belirsiz ürün kararı değildir; onaylanmış ama henüz yürütülmemiş davranıştır.

### Geçici belge betiği kontrolü

`build/revise_gc02_docs.py` Git tarafından takip edilmiyordu ve `build/` ignore
kapsamındaydı. İçeriği tek kullanımlık GC-02 belge dönüşümüydü; takip edilen
kaynaklarda çağrısı/referansı ve çalışan bir Python süreci bulunmadı. Yeniden
kullanılabilir proje aracı olmadığı için yalnızca bu dosya kaldırıldı. Genel
build dizini veya başka kullanıcı dosyaları temizlenmedi.

---

## GC-02 Revised tarihsel karar / Sort Puzzle

Dokunarak yük seçme ve otomatik yükleme geçerlidir. Manuel gemi konumu,
döndürme ve Tetris/serbest istifleme yaklaşımı **replaced/superseded** durumundadır.
Çelişki halinde bu bölüm GC-01 tarihsel kaydından önceliklidir; eski kayıt silinmemiştir.

### Eski varsayımların açık eşlemesi

GC-01 metninde aşağıdaki GD/TK/FY etiketleri ayrı başlık olarak bulunmuyordu.
Bu satırlar talepte belirtilen eski varsayımları ilgili metinlerle eşlemek içindir;
geçmişte bu kodların var olduğu iddia edilmez.

| Eski etiket / konu | Durum | Yerine geçen karar |
| --- | --- | --- |
| GD03 manuel gemi konumu | Replaced | Oyuncu yüke dokunur; yerleşim otomatik. |
| TK01 gemide oyuncu ızgarası | Superseded | Soyut kapasite birimleri; grid yalnızca yardımcı geometri. |
| TK02 oyuncu döndürmesi | Superseded | Yük kabulü yönelim girdisi istemez. |
| TK04 manuel çok katlı istif | Superseded | Görsel istifleme ileriki presentation/otomatik bileşen kararı. |
| FY03/FY04 manuel fiziksel istif varsayımları | Superseded | Gemiye birim ve ağırlık üzerinden otomatik kabul. |
| FY05 fiziksel doluluk | Replaced | Kullanılan birim = toplam birim kapasite hedefi; ayrılma ayrıca GC-04. |
| FY07 manuel döndürme davranışı | Superseded | Genel yönelim modeli korunur, oyuncu yükleme kontrolü değildir. |
| FY08 oyuncunun kullanılamayan gemi hücrelerini çözmesi | Superseded | Oyuncuya fiziksel hücre bulmacası sunulmaz. |
| OPEN-02 eski manuel kat desteği | Superseded | Görsel istifleme açık; Core yük kabulüne kat/hücre şartı konulmaz. |
| OPEN-03 eski manuel dağılım formülü | Replaced | Otomatik yüklemeye uygun Cargo Balance mekanizması yeniden kararlaştırılacak. |
| OPEN-04 eski doluluk tanımı | Replaced | Birim eşitliği tanımlandı; ağırlık doluluğu tek başına yeterli değil. |
| OPEN-11 depo kapasite birimi | Resolved | Depo da konteynerin veri odaklı kapasite birimlerini tüketir. |
| TECH-04 / TECH-05 / TECH-06 | Revised | Geometri yardımcıdır; CargoSize ağırlık/tüketim kaynağıdır; kelime/özellik ID'leri veri olarak eklenir. |

### Uygulanan teknik seçimler

Kapasite pozitif tamsayı kuantumlarıdır; üretim boyutları/değerleri sabitlenmez.
Ağırlık pozitif/sonlu bölüm verisidir, CargoSize'dan okunur. Aynı ID'li çelişen
boyutlar ilgili aggregate/aday havuzunda reddedilir. Gemi/depo toplamları girdiden
türetilir; geçersiz snapshot oluşturulamaz. Kabul sonuçları anlamlı nedenler
taşır. Koşulu olup checker'ı olmayan gemi `requiresMatching` döndürür.
Adayların giriş sırası hedef önceliği değildir; otomatik seçim yapılmaz.
Tek gemi snapshot yükleme, global kaynak/hedef taşıma komutu değildir.

### GC-02 döneminin açık kararları — üstteki GC-03 kaydıyla kısmen çözüldü

1. Birden çok uygun gemide otomatik hedef önceliği.
2. Uygun gemi yokken depoya otomatik/manuel yönlendirme.
3. Vagon ve yeni yüklerin kesin geliş düzeni.
4. Vagon erişim ve gizli yük açılma kuralları/engel çözümü.
5. Boyutların kesin kapasite tüketim tablosu; 1/2/3 yalnızca örnektir.
6. Boyut-ağırlık tablosu, birim/sayısal hassasiyet ve gösterim eşikleri.
7. Otomatik yüklemeyle uyumlu Cargo Balance mekanizması; bölgesel formül seçilmedi.
8. Gemide görsel otomatik istifleme davranışı.
9. Bağlı yükleri farklı hedeflere gönderme etkileşimi.
10. Future Move ile otomatik hedef seçiminin ilişkisi; rezervasyon/hamle sınır durumları.

Undo/kontrol noktası sırası, dönüşüm tarif/köken şeması, Endless formülü,
eşleştirme/AND-OR veri şeması, nokta ID karşılaştırması/global ad alanı, oyun kaydı,
XP/puan/ekonomi/fiyatlar gibi çelişmeyen eski açık kararlar da açık kalır.
Consequence sınırsız bekletmenin LIFO depoyu/zorluğu etkisizleştirme riski korunur;
kurala aykırı yeni sınır eklenmez.

---


## GC-01 tarihsel kayıt — aşağıdaki revizyonla birlikte okunmalı

GC-01 talebindeki kurallar [GAME_RULES.md](GAME_RULES.md),
[GAME_MECHANICS.md](GAME_MECHANICS.md) ve [GAME_DESIGN.md](GAME_DESIGN.md)
belgelerine aktarılmıştır. Üç global aktif gemi, üç sabit yükleme noktası,
FIFO/görünür üçlü, LIFO, atomik grup/dönüşüm ve ücretli yardımsız temel
çözülebilirlik korunur; manuel gemi yerleşimi içeren kararlar aşağıdaki GC-02 revizyonuyla geçersiz kılınmıştır.

## GC-01 teknik seçimleri — uygulanmış, geri alınabilir

| Kimlik | Seçim | Gerekçe / sınır |
| --- | --- | --- |
| TECH-01 | Saf Dart; yeni runtime bağımlılığı yok. | Platform ve sunumdan bağımsız temel. |
| TECH-02 | `final` modeller, snapshot listeleri ve runtime constructor doğrulaması. | Dış listenin mutasyonu modeli değiştiremez; kontroller assert ayarına bağlı değildir. |
| TECH-03 | Opak metin `EntityId`; boş/kenar boşluklu/ASCII kontrol karakterli kimlik reddi. | Üretilen kimlik, biçim normalizasyonu veya rastgelelik yok; metin aynen korunur. |
| TECH-04 | Yerel ızgarada sıfır tabanlı sütun/sağ, satır/aşağı; saat yönünde dört yönelim. | Ekran koordinatı ve izometrik çizimden bağımsız veri temsilidir. Fiziksel yerleşim uygulanmaz. |
| TECH-05 | Boyutlar pozitif tamsayı sınırlar; pozitif sonlu sayısal ağırlık/kapasite. | Değer doğrulamasıdır, ağırlık tablosu veya doluluk/denge hesabı değildir. |
| TECH-06 | Konteyner temel özellikleri isteğe bağlı renk/kategori kimliğiyle sınırlı. | Her yükte hangi özelliklerin zorunlu olduğu varsayılmaz; yokluk eşleşme değildir. Diğer eşleştirme türleri için erken şema uydurulmaz. |
| TECH-07 | Tren/vagon ve depo listeleri girdi sırasını korur; yinelenen üye kimlikleri reddedilir. | Aynı trende yük iki vagonun sahibi olamaz. Bölüm genelindeki registry henüz yoktur. |
| TECH-08 | Depo snapshot sırası alttan üste. | Son üye üst yükü temsil eder; push/pop veya taşıma davranışı yoktur. |

Bu teknik seçimler kesinleşmemiş ürün davranışlarını karara bağlamaz.
Örneğin `GridSize` alanı bütün hücrelerin işgal edildiğini veya geminin dolu
olduğunu göstermez; `Ship` constructor'ı bir geminin ayrılmaya hazır olduğunu doğrulamaz.

## Açık ürün ve uygulama kararları — uygulanmayacak

| Kimlik | Bekleyen karar | Etkileyeceği alan |
| --- | --- | --- |
| OPEN-01 | Boyut-ağırlık tablosu, ağırlık birimi/sayısal hassasiyet ve hafif/orta/ağır eşikleri. | Bölüm doğrulama, Cargo Balance ve gösterim. |
| OPEN-02 | Çok katlı gemilerde yük desteği, kat/üst üste yerleşim kuralları. | Fiziksel yerleşim ve gemiye özgü politika. |
| OPEN-03 | Kesin ön/arka ve sağ/sol denge formülü. | Denge kabulü ve ayrılma. |
| OPEN-04 | Fiziksel doluluğun kesin matematiksel tanımı. | Otomatik ayrılma; yalnızca ağırlık/alan toplamından türetilmez. |
| OPEN-05 | Future Move ve hamle sınırının bütün sınır durumları; eşzamanlı tamamlanma bağı. | Son hakta bekleme/iptal/tamamlama, deterministik zamanlayıcı. |
| OPEN-06 | Undo ve kontrol noktalarında ayrıntılı işlem sırası. | Sayaçlar, rezervasyon, kaynak kilidi, ayrılma ve geçmiş. |
| OPEN-07 | Bağlı yüklerin farklı hedeflerini seçme etkileşimi ve komut sözleşmesi. | Sunum ile atomik motor işlemi arasındaki sınır. |
| OPEN-08 | Dönüşüm tariflerinin kesin şeması ve orijinal kökenin paylaşımı. | Çoğaltma/kayıp önleme, orijinal tamamlanma takibi ve grup bütünlüğü. |
| OPEN-09 | Endless zorluk artış formülü ve bölüm/oturumdaki kesin eşikler. | Yeni yük, zorluk ve zaman davranışı. |
| OPEN-10 | XP, puanlama, ekonomi değerleri ve ücretli ürün/fiyatlandırma. | Sonraki ürün görevleri; GC-01'de değer atanmaz. |
| OPEN-11 | Depo kapasitesinin birimi ve değişken boyutlu yüklerce tüketimi. | Depo sığma kontrolü; GC-01'de adet/alan/hacim seçilmez. |
| OPEN-12 | Gerçek hücre işgali, yük konumları/engeller ve fiziksel erişilebilirlik şeması. | Yerleşim ve erişim doğrulaması; şu an yalnızca boyut/koordinat değerleri vardır. |
| OPEN-13 | Yükleme noktası ID biçimi ve sırasının karşılaştırma tanımı; bölüm genelinde ID ad alanı. | Kesinleşmiş ID sıralı ayrılmayı deterministik uygulama. |
| OPEN-14 | Kelime/özellik koşullarının ve AND/OR ifadelerinin veri şeması; çevrimdışı ilişki kataloğu. | Eşleştirme, gizli koşul ve ipuçları. |
| OPEN-15 | Gelecek oyun kayıt/oturum formatı, kontrol noktası uygunluğu ve sürümleme. | Journey bölüm sonu kaydı ve Endless sürdürme. |

## Kaydedilen risk

Consequence transfer noktası sınırsızdır ve bölüm politikasına göre sınırsız
bekletebilir. Bu durum geçici depoyu/zorluğu etkisizleştirebilir. Kesinleşmiş
kurala aykırı bir sınır eklenmedi; sonraki bölüm tasarımı ve doğrulama kapsamına
taşındı. Ayrıca çözücü zaman aşımı, çözülemezlik kanıtı olarak kullanılmayacaktır.

## GC-01 arşivi — önceki GC-02 hazırlık notu (superseded)

GC-01 temel veri modelleriyle ilerlenebilir; fakat sonraki davranışın dayandığı
açık kararlar çözülmeden ilgili algoritma tasarlanmamalıdır. Bu kayıt GC-02'yi
başlatma veya bütün açık konuların karara bağlandığı anlamına gelmez.
