# Sail & Solve — Özgün mekanikler

## Final Core update (2026-12-03)

Solver/generator and persistence reuse all five existing mechanics. Actual command/replay tests cover pending reservations, balance, linked groups, areas and transformation sequence/lineage across checkpoints.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Endless reuses Future Move, Consequence, Linked Cargo, Cargo Balance and Cargo Transformation. Refill is atomic; reserved sources, held cargo, shared conditions and lineage remain validated.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Mechanics selected by campaign content

Journey configuration references the existing mechanic engines; no second engine
or alternate completion rule is introduced. Catalog validation checks that declared
mechanics exactly match GameConfiguration flags and three global loading docks.
The development sequence covers ordinary manifests, Future Move, Consequence plus
Future Move, Linked Cargo plus Future Move, independent Cargo Balance, independent
Cargo Transformation, and all five together. The final authored solution performs
Merge, Split and Convert, ships all live descendants, completes original roots and
wins through actual manifests. Existing GC-10?14 fixtures and solutions remain
unchanged; the campaign starter alone adds explicit time/checkpoint policies.
Mechanic queries, panels, transfers, group choices and committed animation events
continue through DenseHarborScreen/HarborSession and central GameEngine.

## GC-14 - Merge / Split / Convert integration

Typed TransformationRecipe inputs reference the existing matching catalog's ordered
condition IDs. Outputs reuse CargoSize and CargoProperties. Known identity and
consistent size checks apply to authored outputs, and contradictory conjunctions
are rejected. Gameplay evaluates the same CargoMatchingEngine used for ships.

TransformCargo is a versioned GameEngine command. Private proposals remove all
ingredients, run existing wagon blocker removal/flow, append a validated lineage
record, create every output and charge the station. Only then is one state/event
result published. Existing pending Future Move completion runs after that instant
operation. A late commit-check test hook proves rollback at the publication boundary.

CargoLineage is historical, not a second owner registry: append-only records and
immutable root indexes validate consumption, new IDs and surviving obligations.
No consumed cargo is included in allCargo. Existing ordinary transfers preserve
this ledger and the exact CargoContainer objects; arbitrary new/deleted/changed
cargo fails aggregate inventory validation.

Ship admission, balance region allocation, reservations and FIFO work normally
for outputs. Transforming an active/departed ship manifest is deliberately closed;
independent retrieval must follow its existing rules before any permitted depot
recipe. Group depot/retrieval/cross-area routes remain closed.

## GC-13B.2 - Cargo Balance across existing routes

All approved normal routes use the same CargoTransfers preflight and ShipFlow:
area A/B to ship, shared ship, direct crossing, holding-point release, shared or
separate depot reload, and independent ship-to-depot retrieval. Private proposed
owner changes are published only after validation; a failed load keeps holding
contents, inventory, region weights, counters, and history intact.

Automatic allocation follows the configured four-region cycle. Explicit
`continueSequence` removal consumes vacant positions without moving surviving
cargo. A reloaded identity receives a fresh position. Existing Future Move
`issueSequence` allocation keeps issued regions stable across retrieval,
cancellation, and out-of-order completion. Real and projected balances remain
separate. The T -> T+1 issuing command and T+1+D completion contract is unchanged.

Two/three-member Linked Cargo distributions retain atomic same/different-ship
capacity, weight, region reservations, and rollback with Consequence reachability.
Group depot use, group retrieval, cross-area group transfer, and delayed direct
area transfer remain closed. Normal undo/checkpoint snapshots retain exact regions;
GC-10/GC-12 unresolved rewind/economy policies remain unresolved.

## GC-12 — Linked Cargo ve atomik grup transferi

LinkedCargoOptions, sıralı üyeler ve global yükleme noktaları üzerinden en çok 3³ dağılımı deterministik değerlendirir. Her aday mevcut matching/kapasite/ağırlık validator'ını kullanır; aynı gemiye atanmış önceki üyeler ve Future Move rezervasyonları toplama katılır. Öncelik, maksimum dolum veya hedef politikası icat edilmez. Bilinen geçerli alternatif varsa açık seçim yapılabilir; belirsiz tek alternatif otomatik seçilmez.

TransferCargoGroup bütün kaynak adreslerini ve üye→gemi haritasını yeniden doğrular. Özel yard/fleet önerilerinde bütün çıkarmalar ve yüklemeler tamamlanmadan durum yayımlanmaz. Sonra tren akışı ve yükleme noktası sırasıyla gemi ayrılma/FIFO yanaşma akışı bir kez çalışır. Geç hata tüm öneriyi atar; cargo kimlik kümesi korunur.

## GC-11 — Consequence mekanik bağlantısı

ConsequenceConfiguration mevcut sahiplerin bağlantılarını tanımlar;
CargoTransferState.consequence gerçek ek depolar ve transfer noktası yüklerini
aynı global envantere katar. CargoTransfers.prepare/execute alan geçişlerini
normal doğrulama, CargoRemoval, StorageFlow, ShipFlow ve kimlik bütünlüğü sınırında
yürütür. Yeni motor yoktur. Doğrudan geçiş aynı atomik işlemde erişilebilir gemiye
yükler; bekletme noktası ayrı gerçek sahibi ve receiving area bilgisini tutar.

Maliyet, çıkarma sırası ve hedefleri açık yapılandırılır. Belirsiz politikalar
incomplete/ret kalır. Future Move kaynak kilitleri ve global rezervasyonları aynı
komut yolunda korunur; gecikmeli alan transferi eklenmez. Undo geçmişi işlem
maliyetini saklar; nokta/ek depo snapshot'ları GC-08 restorasyonuna dahildir.
Ayrıntılar ve tasarım riski [GAME_RULES.md](GAME_RULES.md), [DECISIONS.md](DECISIONS.md).

## GC-10 — Merkezi mekanik bağlantısı

Future Move ikinci motor değil, GameEngine'in future_move_engine.dart part'ıdır.
CargoTransfers.prepare akış çalıştırmadan doğrular; gemiye gecikmeli komut bir
referans/rezervasyon oluşturur. GameState.futureMoves değişmez işlem durumlarını,
iptal bakiyesini ve sıradaki kimliği taşır. Kilit/rezervasyon sadece pending
kayıtlarından türetilir; ikinci cargo sahipliği yoktur. Vade issuedTurn+delay'dir.
Tamamlanma mevcut atomik kaldırma, engel, vagon, gemi ve FIFO akışlarını kullanır.
Turun bütün yüklemeleri sonrasında tek ShipFlow, eşzamanlı hazır gemilerin
mevcut yükleme noktası ID sırasını ve FIFO atamasını korur.
GameCommandResult.transfers bir komutun bütün gerçek transferlerini taşır;
transfer son kayda uyumluluk erişimidir. Bekleme/iptal/sonuç/undo ayrıntıları
[GAME_RULES.md](GAME_RULES.md) içindedir. Önceki “henüz yok” notları tarihseldir.

## PRO-02 — Çoklu engelleyici ve bırakma akışı

WagonCargoAccess.blockedBy aynı değişmez kümedir; ikinci konum/engel motoru yoktur.
Wagon bütün grafiği Kahn geçişiyle O(V+E) ve iteratif doğrular. CargoRemoval seçili
ID'yi bütün ilişkilerden çıkarır; kalan herhangi bir bloker erişimi kapatır.
CargoAccessibility, GameLegalMoves ve CargoTransfers mevcut yollarını kullanır.
multipleBlockersUnsupported enum'u API uyumluluğu için kalır, artık üretilmez.

HarborDragController yalnız sunum durumudur. Gerçek jest başlangıcında bir
HarborSelection bileti alır; uygun gemi/depo bölgeleri Core sorgusuyla vurgulanır.
Geçerli bırakma önce UI PendingHarborDrop üretir; normal depo için açık onay
beklenir, ardından sürümlü TransferCargo yürütülür. Bu UI beklemesi Future Move,
rezervasyon veya GameState içindeki gecikmeli işlem değildir.

İptal, eski sürüm, yanlış kaynak/hedef ve tekrarlı callback durumu değiştirmez.
Başarılı animasyon yalnız görseldir; aynı komut veya ayrılma yeniden uygulanmaz.
Gemiye basılı tutmak son yükü geri taşıma kısayoludur; manifestten herhangi bir
bağımsız yük seçilebilir. Bu kısayol gemiye LIFO kuralı eklemez.
PRO-01 tekli engelleyici/33 hamle çözümü klasik ekran seçeneğinde korunur.

## GC-09 — Sonuç ve devam edebilirlik

GameOutcomeKind: canContinue, recoveryAvailable, incomplete, won, lost.
Normal hareketler GameLegalMoves içinde dört yol için hedef/seçenek sayılarıdır;
depo yönü açık onayla yürütülebilecek seçenektir. Salt kapasite yeterli değildir:
CargoTransfers.options gerçek matching, grup, LIFO ve hak kontrollerini uygular.
Sınır tükenince yürütülebilir seçenek sayıları sıfırdır; eksik veri bilgisi korunur.

Undo gerçek geçmiş/ayrılma engeli/bakiye/oturumla; checkpoint ayrıca yayımlanmış
yetki, ata, sonlu kullanım ve authorize maliyetiyle doğrulanır. Yapısal checkpoint
uygunluğu tek başına kurtarma değildir. Sonuç motoru saf checkpoint doğrulayıcısını
çalıştırabilir; query mevcut raporu okur, restore bir kez yeniden yetkilendirir.

JourneyGoalCheck ek hedefin satisfied/unsatisfied/incomplete sonucunu doğrular.
OutcomeContinuationCheck yalnız açık entegrasyon sinyalidir: none, pending,
recoveryAvailable veya incomplete. Varsayılan yardım/bekleyen işlem yoktur.
Future Move bekleyen işlemleri gelecekte bu sınıra bağlandığında erken kaybetme
engellenmelidir; kuyruk, rezervasyon, scheduler veya yardım motoru eklenmedi.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Snapshot restorasyonu

UndoCommand son geçmiş düğümünün before GameState'ini merkezi motorda yükler.
Transfer/otomatik akış yeniden oynatılmaz. Güncel undo -1, snapshot hamle/tur,
güncel version +1 uygulanır. Ret aynı GameState'i korur.

CreateCheckpoint ve RestoreCheckpoint ayrı komutlardır. Yeni checkpoint eskisini
değiştirir; başarılı restore yetkiyi tüketir. Ayrılma geçmiş/checkpoint'i kapatır.
Restore sayacı, güncel undo ve tüketilmiş geri taşıma hakları geri kazanılmaz.
No-op, gelecekteki/terk edilmiş dal ve başka oturum reddedilir.

Sıklık, manuel/otomatik üretim, nihai hak/undo ekonomisi, ayrılan gemilerin
gelecekteki checkpoint politikası ve süre/hamle ilişkisi açık kalır.
Future Move, Consequence, Linked Cargo, Balance ve Transformation politikaları
uygulanmadı. GC-09 kazanma/kaybetme bu kapsamda değerlendirilmez.

Durum: kesinleşmiş ürün kuralları; GC-07 kapsamında bu mekaniklerin tam davranışları veya
yapılandırma sınıfları uygulanmamıştır. Her mekanik bağımsız etkinleştirilebilir
ve diğerleriyle birlikte kullanılabilir olacaktır.

## GC-04 gemi akışıyla bağlantı sınırı

`ShipFleet` tam üç noktada global en fazla üç aktif gemiyi yönetir; Consequence
alanları bu sınırı çoğaltmaz. `ShipTargets` yalnız fiziksel aday ile tam kabulü
ayırır; GC-06 checker'ı olmadan otomatik hedef kararı vermez. Seçim güncel filo
üzerinde tekrar kontrol edilir; Future Move rezervasyonu gerçek yük sayılmaz.

`Ship.departureConditionIds` ve saf `ShipDepartureCheck`, ilerideki ek ayrılma
koşullarının bağlantısıdır. Yapılandırılmış koşul checker olmadan tamamlanmamış
sonuç verir; Cargo Balance sahte başarılı sayılmaz. Denge formülü, rezervasyon,
zamanlayıcı ve bağlı grup atomikliği uygulanmamıştır. Hedef aşımı politikası açıktır.

`departReady` başlangıçtaki hazır gemileri sabit nokta ID sırasıyla işler; FIFO'dan
hemen gelen gemiyi aynı çağrıda yeniden işlemez. Ayrılmış manifest ve `preventsUndo`
bilgisi korunur; undo, Journey hedefi veya Endless skor hesabı gerçekleştirilmez.
Boş kuyruk kazanma/kaybetme kararı değildir. GC-05 dört temel taşıma yolunu atomik
birleştirir; GC-07 normal oturum/tur sayımını yönetir. Aşağıdaki özgün mekaniklerin
motorları henüz uygulanmaz.

## GC-07 oturum ve tur bağlantısı

GameEngine normal başarılı taşıma için tek hamle/tur ilerletir; GameState turu 0'dan
başlar. Future Move ileride bu sayacı kullanabilir; bekleme/iptal, zamanlayıcı,
kilit ve rezervasyon bu aşamada yoktur. Bu mekaniklerin gelecekteki işlem sırası
GC-07'nin normal taşıma sırasından türetilmez. Journey süre ve Endless gerçek zaman
politikaları da uygulanmadı.

Geri taşıma ayrı hakkı ve normal hamle/turu tüketir; genel undo değildir. GC-08
için eski snapshot ve gemi ayrılma engeli korunur, geçmiş/restore motoru oluşturulmaz.
GC-09 için kalan hamle ve ilerleme sorgulanır; sınır tükenmesi sonuç kararı değildir.
Doğrulanamayan Linked Cargo bilgisi hâlâ tekli taşıma izni vermez. Yoğun arena için
PRO-02 ile aynı-vagon çoklu engelleyici desteği uygulanmıştır; vagonlar arası fiziksel engelleme açık kalır.

## GC-06 kabul motoruyla sınır

`CargoMatchingEngine` M01–M05 koşullarını doğrular ve mevcut `CargoMatchingCheck`
sözleşmesine `check` ile bağlanır. Bu kabul; Linked Cargo bağımsızlığı, Future Move
kilidi/rezervasyonu veya Cargo Balance ayrılma koşulunun kanıtı değildir.
GC-05 grup uygunluğu sözleşmesi ve GC-04 ek ayrılma kontrolleri ayrı korunur.
Gizli gemi koşulu, vagondaki özel gizli yük davranışı değildir; temel vagon yüklerinin
VG04 görünürlüğü değişmez. Tam ipucu yardım sistemi GC-17'ye aittir.

## GC-05 tekli taşıma güvenlik sınırı

`CargoGroupCheck` güvenilir bölüm/grup verisi üzerinden `independent/linked/unknown`
döndürür. Eksik checker veya unknown sonuç işlem izni oluşturmaz. Bilinen linked
yüke tekli taşıma komutu reddedilir; gemiden depoya geri alma da yasaktır. Test
callback'leri üretim grup motoru değildir. GC-12 atomik grup taşıması henüz yoktur.

Gemiden depoya geri taşıma genel undo değildir; yalnız mevcut aktif manifesti
ve LIFO depoyu değiştirir, başarıda bölümden gelen bir hakkı tüketir. Kaynak vagon
yerleşimini geri yüklemez; ayrılmış gemiyi çağırmaz ve bağlı grubu parçalayamaz.
Normal vagon-depo yasağından ayrı bir işlem türüdür.

Future Move kilidi ve rezervasyon henüz desteklenmez; bu veri olmadan bekleyen yük
gerçekten taşınmış sayılmaz. Consequence ikinci alan/istasyon, dönüşüm tarifleri,
kimlik üretimi ve Cargo Balance formülü eklenmedi. Hedef aşımı politikası açıktır.

## GM01 — Future Move

- Belirli konteynerler gecikmeli taşınır; gecikme miktarı bölüm ve konteyner
  verilerinden gelir ve işlem öncesinde oyuncuya gösterilir.
- Normal ve gecikmeli taşıma birlikte kullanılabilir.
- Bekleyen konteyner kaynakta kilitli kalır; altındaki/arkasındaki erişilemeyen
  yükleri açmaz. Hedefte gereken kapasite rezerve edilir.
- Bekleyen işlem sayısı ve iptal hakkı bölüm tarafından sınırlandırılır.
- Başarılı iptal bir tur tüketir; ilgili kilit ve rezervasyonları kaldırır.
- Bir tur bekleme ve en yakın bekleyen işlemin tamamlanmasına kadar ilerleme
  seçenekleri vardır. İlerletilen her tur, hamle sınırı varsa bir hamle hakkı tüketir.
- Tamamlanma deterministiktir. Kaybetme kararı verilmeden önce bekleyen işlemler değerlendirilir.
- Eşzamanlı tamamlanmaların bağlayıcı sırası ve hamle sınırındaki bütün sınır
  durumları açık karardır; GC-02 bir zamanlayıcı veya rezervasyon motoru oluşturmaz.

## GM02 — Consequence

- İki bağlantılı yükleme alanı olabilir. Transfer yönü bölüm yapılandırmasına
  bağlıdır: tek veya çift yönlü olabilir.
- Geçici depo ortak veya alanlara özel olabilir; gemi erişimi alanlara göre değişebilir.
- Global aktif gemi sayısı yine üçtür.
- Transfer noktası bölüm verisinden gelir ve kapasitesi sınırsızdır.
- Bölüm politikasına göre doğrudan geçiş veya sınırsız bekletme için kullanılabilir.

**Tasarım riski:** sınırsız bekletme, LIFO geçici depoyu ve bulmaca zorluğunu
işlevsiz bırakabilir. Bu kesinleşmiş kapasite kuralı sessizce daraltılmaz;
etkin politikalar, hedefler ve çözülebilirlik/zorluk doğrulaması sonraki tasarımda
birlikte değerlendirilmelidir. Bu belge yeni bir transfer sınırı koymaz.

## GM03 — Linked Cargo

- Gruplar iki veya üç konteynerdir; üyeler aynı vagondadır ve aynı renk/kategoriye sahiptir.
- Taşınma için bütün üyeler erişilebilir olmalıdır.
- Grup taşıması atomiktir. Üyeler tek işlemde farklı uygun hedeflere gönderilebilir;
  hedeflerin tamamı geçerli değilse hiçbir üye taşınmaz.
- Gecikmeli grup taşıması tek işlem olarak aynı anda tamamlanır; bütün hedef
  kapasiteleri rezerve edilir.
- Bağlı konteynerler gemiden depoya geri alınamaz.
- Dönüşüm yalnızca bütün grup uygun tarifi sağladığında ve grup bütünlüğü korunarak yapılabilir.
- Farklı hedefleri seçmenin kullanıcı etkileşimi ve komut veri biçimi açık karardır.

## GM04 — Cargo Balance (korundu, uygulama yaklaşımı değişti)

- Yük dengesi mekaniği iptal edilmemiştir; ağırlık verisi korunur.
- Oyuncunun gemide yük konumu/döndürme seçmesi ve manuel istifleme temeli superseded durumundadır.
- Otomatik yüklemeyle uyumlu denge mekanizması kullanıcı tarafından daha sonra kesinleştirilecektir.
- Bölgesel ağırlık dağılımı, ön/arka veya sağ/sol hesap formülü, otomatik dengeleme
  algoritması ya da yeni ayrılma testi bu görevde seçilmez/uygulanmaz.
- Hafif/orta/ağır gösterim eşikleri ve kesin ağırlık tablosu da açık kalır.

## GM05 — Cargo Transformation

- Özel istasyonda birleştirme, parçalama ve özellik dönüştürme desteklenir.
- Haklar sınırlıdır; dönüşüm anlıktır ve bölümde tanımlı geçerli tarifle yapılır.
  Tarif dışı serbest dönüşüm yoktur.
- İşlemler atomiktir; izinsiz yük çoğaltılması veya kaybı önlenmelidir.
- Orijinal yük kökeni korunur. Çıktılar gönderildiğinde orijinallerin tamamlanması
  doğru takip edilir; yalnızca çıktı sayısını saymak yeterli değildir.
- Bağlı grup ancak uygun tarif ve korunmuş grup bütünlüğüyle dönüştürülebilir.
- GC-14 recipe/lineage schema and validation are implemented in the current section
  above; production recipes and alternative policies remain open.

## Otomatik yükleme ile birlikte kullanım sınırı

GM01 hedef kapasitesini ileride rezerve edebilecek; bekleyen yük kaynakta kilitli
kalacaktır. GC-02'nin güncel kalan kapasitesi yalnızca yüklü konteynerlerden
hesaplanır; henüz rezervasyon, kilit, zamanlayıcı veya gecikmeli komut yoktur.
Future Move ile otomatik hedef seçiminin ilişkisi açık karardır.
GM02 transfer/depo/erişim politikaları, GM03 atomik grup taşıması ve GM05 tarif/köken
takibi korunur; GC-03 bunların motorlarını oluşturmaz.

## GC-03 ile sınır

Kaynakta bekleyen Future Move yükü henüz kaldırılmış sayılmaz; mevcut snapshot
aynı kaldıkça engellediği yük açılmaz. Gerçek kilit/zamanlayıcı/rezervasyon motoru
yoktur. Gelecekte kaynak kaldırma önerisi ancak ilgili bütün kontroller sonrasında
global kaynak-hedef commit'iyle uygulanacaktır.

Tek yük erişim sorguları Linked Cargo doğrulamasında yeniden kullanılabilir;
GC-03 parçalı grup taşımasını yetkilendirmez. Atomik grup komutu ve global
bütünlük GC-12'ye aittir. Çoklu tren desteği Consequence/alan transferini etkinleştirmez.
Cargo Balance ağırlıkları ve dönüşümün köken gereksinimleri korunur; kaynak kaldırma
API'si denge veya dönüşüm motoruyla birleştirilmez.
