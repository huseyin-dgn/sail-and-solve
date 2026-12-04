# Sail & Solve — Kesinleşmiş oyun kuralları

## Final Core update (2026-12-03)

Finite/null move limits now use platform-safe arithmetic. The Chrome shift sentinel bug is fixed. Existing legal routes, final-move win, helper accounting and three global ship points remain authoritative.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Configured Endless refills through the existing three-berth fleet and real dead-end rules. Legal-action hints and bounded assistance never bypass engine rules. Journey stars derive only from actual terminal wins.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Journey progression and limits

A campaign declares stable port/group/level IDs, positive content versions, an
explicit start, ordered levels and one preceding-level unlock dependency. Only
playable, verified content may start. UI route arguments cannot bypass Core unlock
validation. Results derive from a terminal state matching the authorized attempt's
configuration object and session ID; a UI boolean cannot complete a level.
Actual manifests, lineage-aware root obligations, FIFO, move costs, legal recovery,
Future reservations, transformation rights and existing terminal barriers remain
central GameEngine rules. Winning on the final permitted move still wins.

Timing is opt-in for Journey only. Every configured policy explicitly declares
animation accounting, background pause, deadline, expiry and rewind behavior.
Commands at elapsed == limit are allowed; elapsed > limit loses before executing
that command. Expiry freezes pending work and ownership without advancing Future
turns. A terminal state cannot win later or emit another terminal event. Invalid
or stale commands cannot inject time. Pulses update elapsed without changing the
gameplay version, so an otherwise valid drag is not invalidated by a timer tick.
Undo and checkpoint keep spent active time; they cannot refund the clock or bypass
existing departure, pending-operation or rights barriers. The development starter
has 300000 ms, excludes animation time, pauses in background and allows two
checkpoint restores. Other development levels have no clock. Restart creates a
fresh session and clock; exit discards unfinished play after confirmation.

## GC-14 - Current transformation rules

- Merge has multiple inputs and one output; Split one input and multiple outputs;
  Convert one input and one output. All output properties are fully redefined by
  the recipe. Convert creates a new identity and consumes the previous identity.
- Only explicitly allowed active-wagon, accessible LIFO-depot, holding-point or
  same-station-output inputs are accepted. All ingredients must already be
  accessible; selecting a blocker does not authorize its blocked dependent.
- Station processing and output-bay capacities use explicit capacity units. The
  bay is a bounded output owner, not a temporary depot or ingredient staging area.
  Outputs cannot be written directly to ships or fake wagons.
- All ingredients, matching, locks, group membership, area access, capacity,
  output space and rights validate before publication. Failure consumes nothing,
  emits no successful events and cannot advance train/ship flow.
- Complete linked groups may merge only through an explicit wagon-only
  completeGroupsToIndependent recipe. Group identity is retained in history;
  outputs are independent. Partial groups and implicit new groups are forbidden.
- A shared station may be accessed by authored areas, but one operation must use
  a single permitted area. Outputs retain that area. The bay cannot bypass a
  Consequence connection or transport outputs across areas.
- Positive station rights costs bound recipe cycles. Supported undo policy is
  explicit preserveSpentRights; consumed rights never reappear through undo or
  checkpoint. Missing policy safely denies transformation rewind.
- Future locks and reservations remain authoritative. A transformation's explicit
  turn advancement completes due operations afterward in existing deterministic
  order, without extra player moves. Generated outputs use explicit immediate
  transport; delayed transformation/generated-output scheduling are not enabled.

CT01-CT05/TK10-TK11 behavior is implemented through these central rules; the
historical sections below must be read with this GC-14 extension.

## GC-13B.2 - Integrated balance rules

- Consequence areas reference the same global fleet (at most three active ships).
  Loads from both areas share each ship's capacity, weight, and balance ledger.
  Existing source-area and destination-dock reachability still apply.
- Holding-point cargo has one owner and no actual ship weight/region. A legal
  delayed release can reserve a region; only completion makes it actual cargo.
  Direct crossings validate the destination area's ship access atomically.
- Balance-enabled retrieval requires explicit
  `CargoBalanceVacancyPolicy.continueSequence`. Missing policy returns incomplete.
  Removal subtracts the original region's weight, keeps surviving assignments,
  and never compacts cargo. Reloading uses a fresh sequence/region.
- LIFO, depot capacity/access, retrieval allowance, linked-member retrieval bans,
  departed manifests, and failed-command snapshot identity remain authoritative.
- Departure requires target occupancy, legal weight, both actual axis tolerances,
  other existing conditions, and no outstanding reservations. Forecast balance
  cannot authorize departure. Replacement ships start with their own clean state.
- Undo/checkpoint restore saved assignments rather than reallocating. Retrieval
  allowances remain monotonic under the existing GC-08 rules; spent rights are
  not refunded. GC-10 pending-operation and departure barriers remain in force.

These rules extend GC-13A/B.1; older milestone limitations below are historical.

## GC-12 — Linked Cargo ve atomik grup transferi

Grup üyeleri başlangıçta aynı vagon referansını, açık renk ve kategori kuralını paylaşır. Yinelenen/çakışan üyelik, eksik yük, farklı kaynak veya çelişkili özellik reddedilir. Grup içi engelleyici istisnası yoktur: bütün üyeler mevcut fiziksel erişim motorunca erişilebilir olmalıdır.

Tekil gemi, depo, geri alma ve Consequence aktarım komutları grup üyesini ayıramaz. Grup depo/geri alma/alanlar arası taşıma politikaları henüz tanımlı değildir ve desteklenmez. Normal tekil yük kuralları korunur. Hamle ve tur maliyeti açık LinkedCargoCost ile belirlenir; eksik maliyet incomplete verir, ücretsiz eylem varsayılmaz.

## GC-11 — Alan, geçiş ve depo sözleşmesi

- Consequence isteğe bağlıdır. Kapalı bölümlerin API ve normal 1 hamle/1 tur
  davranışı korunur. Açık bölüm tam iki alanı ve geçerli bağlantıları doğrular.
- Her tren tam bir alana aittir; vagon alanı treninden türetilir. Gemi erişimi
  yükleme noktası bağlantısından gelir. Aynı global filo/rezervasyon ve FIFO
  kullanılır; yeni gemi geldiği noktanın erişim politikasını devralır.
- TransferCargo, areaId ve CargoDestination.areaTransfer ile kaynak, fiziksel
  erişim, grup bağımsızlığı, nokta, yön, hedef alan ve Future Move kilidini tekrar
  doğrular. Başarılı aktarım atomiktir; cargo kimliği/özellikleri aynen korunur.
- unlimitedHolding noktasında gerçek TransferPointCargo üyeliği oluşur. areaId
  yükün kullanılabildiği alandır; kopya sahiplik, sahte vagon veya LIFO depo değildir.
  Kapasite ve bekleme süresi sınırsızdır. Çıkarma sırası nokta genelinde açık
  any/fifo/lifo; çıkarma hedefleri açık shipOnly/shipOrStorage yapılandırmasıdır.
- direct politikası yalnız açık selectedShip hedef politikası ve komuttaki
  directShipId ile çalışır. Gemi diğer alandan erişilebilir ve bütün mevcut
  kabul kurallarına uygun olmalıdır. Noktada bekleyen üyelik oluşturulamaz.
- Geçiş cost ve noktadan normal çıkarma releaseCost açık consumeMove/advanceTurn
  bayraklarıdır. Null maliyet/sıra/hedef politikası tahmin edilmez; işlem reddedilir
  ve belirsizlik sonuç değerlendirmesinde incomplete olarak korunur. Bayrakların
  dört birleşimi bölüm tarafından açıkça seçilebilir; yeni transfer hakkı yoktur.
- Ortak depo tek LIFO sahibidir; komutun alanı açık seçilir. Ayrı depolar kendi
  kapasite ve LIFO sıralarını korur. Erişilebilir uygun gemi varken normal depolama
  reddedilir; diğer alanın erişilemeyen gemileri depo iznini engellemez.
  Gemi geri taşıma hakkı global ve ayrıdır; gemiden noktaya kaçış yolu eklenmedi.
- Kaynaktan gerçek kaldırma mevcut aynı-vagon çoklu engellerini günceller. Bir
  engelin ayrılması diğer engel mevcutken yükü açmaz. Snapshot restore özgün
  alan/nokta/depo/bloker üyeliğini korur; sürüm monoton, haklar çoğaltılmaz.
- Bekleyen Future Move yükü alan değiştiremez. Rezervasyonlar alanlar arasında
  globaldir; pending kaydı kaynak alanını da tutar, tamamlanma erişimi tekrar
  doğrular. GC-10'un T→T+1, vade T+1+D ve ilave hamlesiz tamamlanması korunur.
  Gecikmeli alan geçişi tanımlanmadı. Doğrudan gecikmeli gemi geçişi ve GC-10'un
  1/1 maliyetiyle çelişen gecikmeli nokta çıkarma güvenle reddedilir.
- Yasal hamle değerlendirmesi tüm alanları, nokta çıkışlarını, geçişleri,
  depoları ve Future Move/kurtarma yollarını kapsar. Tek alanda tıkanma kayıp
  değildir. Alana geçiş veya noktada bekleme gönderim sayılmaz; kazanma yalnız
  başlangıç envanterinin gerçek ayrılmış manifestlerini sayar. Solver yoktur.

## GC-10 — Güncel tur ve gecikmeli taşıma sözleşmesi

- Komut öncesi T, başarılı komut sonrası T+1'dir. D pozitif gecikmesinin vadesi
  T+1+D: D=1 aynı komutta değil sonraki başarılı tur sonunda tamamlanır.
- Kaynak, erişim, grup, eşleştirme, gerçek + rezerve kapasite/ağırlık ve bekleyen
  sınırı önce doğrulanır. Sınır doluyken komut sonunda yer açılacak olması izin
  vermez. Ret hak/hamle/tur/sürüm tüketmez. Gecikme yalnız gemiye gönderimde uygulanır.
- Bekleyen yük tek sahibi olan kaynağında kilitlidir; tekrar taşınamaz. Çoklu
  engeller gerçek kaldırmaya kadar kalır. Depoda bekleyen üst yükün üzerini
  kapatacak push güvenle reddedilir; LIFO dışı kaldırma eklenmez.
- Tur sonunda vadeler artan, eşit vadede oluşturma sıra numarası artan işlenir.
  CargoTransfers kendi rezervasyonunu gerçek yüke atomik dönüştürür; diğer
  rezervasyonlar korunur. Rezerve hedef ayrılmaz ve FIFO ile değiştirilmez.
- Aynı turun normal ve gecikmeli yüklemeleri bittikten sonra gemi ayrılma akışı
  bir kez çalışır. Aynı turda hazır gemiler mevcut nokta ID sırasıyla ayrılır ve
  FIFO sırası korunur; tamamlanma sıra numarası gemi hedef önceliği değildir.
- Otomatik tamamlanma ek hamle/tur tüketmez. Yeniden doğrulama başarısızsa yük
  kaynağında kalır; failed kaydı/olayı oluşur, kilit ve rezervasyon serbest kalır.
- WaitFutureMove bir tur veya en yakın vadeye ilerler. Her tur bir hamledir.
  Limit aşılmaz; her ara turun tamamlanmaları ve gerçek sonucu değerlendirilir.
  Son hakta tamamlanma önce işlenir; gerçek kazanma limit kaybından önce gelir.
- Başarılı iptal bir iptal hakkı ve bir tur tüketir; aynı turdaki diğer vadeler
  işlenir. Hamle maliyeti açık cancellationConsumesMove true/false politikasıdır;
  null ise kesinleşmemiş politika nedeniyle iptal reddedilir. İptal yükü kaldırmaz.
- Future Move değişimleri geçmiş/checkpoint sınırıdır. Bekleyen işlemde undo ve
  checkpoint kapalıdır; sonraki normal undo iptal haklarını/ayrılan gemileri geri
  getiremez. Sürüm monoton kalır; eski komutlar yeniden geçerli olmaz.
- Bekleme/iptal gerçekten kullanılabilirken yalnız normal hamle yokluğu kayıp
  değildir. Bekleyen yük gönderilmiş sayılmaz; limitte kullanılamayan bekleme
  kurtarma sayılmaz. Kazanma gerçek ayrılmış manifest koşullarını gerektirir.

Bu bölüm aşağıdaki GC-07/GC-08 tarihsel eksiklik notlarından daha günceldir.

## PRO-02 — Güncel arena ve sürükleme sözleşmesi

- blockedBy birden fazla benzersiz doğrudan engelleyici içerebilir. Bütün
  engelleyiciler kaldırılmadan yük açılamaz. Bir kaldırma birden fazla yükü açabilir.
- Kendi kendini engelleme, yinelenen ilişki, eksik/vagon dışı referans ve herhangi
  bir daldaki döngü reddedilir. Tekli engelleyicili bölümler aynı şekilde çalışır.
- Görsel katman/çizim sırası oyun kuralı üretmez. Erişim GameQueries ve mevcut
  kaynak üyeliğinden gelir; örtüşme doğrulaması yetkili ilişkilerle tutarlı olmalıdır.
- Sürükleme başlamak hamle değildir. Oturum, sürüm ve kaynak başlangıçta yakalanır;
  bırakmada güncel tam kabul/kapasite/ağırlık yeniden doğrulanır. Başarı yalnız
  GameEngine komutuyla olur. Geçersiz bırakma/iptal hak, hamle veya tur tüketmez.
- Depoya normal taşıma yalnız uygun gemi yokken ve açık onayla; depo çıkışı LIFO.
  Gemiden geri taşıma ayrı hakkı tüketir. Sürükleme bu kuralları esnetmez.
- Üç nokta, FIFO, otomatik ayrılma, manifest, undo engeli ve GC-09 sonuçları
  korunur. Eski sürükleme ayrılmış gemiyi veya yeni oturumu değiştiremez.
- Undo aynı snapshot erişimini ve özgün arena konumunu geri getirir. Çoklu engelli
  yük yasal hamle sayılmaz. Kurtarma varken erken kaybetme ekranı açılmaz.

PRO-02 aynı-vagon çoklu bloker sınırını günceller; aşağıdaki tarihsel tek-bloker
kısıtları güncel uygulama sınırı değildir. Vagonlar arası referans yasağı korunur.

## GC-09 — Güncel kazanma ve kaybetme kuralları

- Başlangıç yük kimlikleri değişmez yapılandırmada tutulur. Aktif/bekleyen vagon,
  diğer tren, depo, aktif/kuyruk gemisi ve ayrılmış manifestler aynı üyelik
  sisteminden okunur; kimlik kaybı veya tekrarı kazanma sayılmaz.
- Journey kazanması bütün özgün yüklerin ayrılmış manifestlerde olması ve varsa
  ek hedeflerin doğrulanmasıdır. Boş vagon/kuyruk veya üç geminin ayrılması yetmez.
- Yasal hamleler mevcut tam kabul kurallarıyla belirlenir: vagon-gemi tek/çok
  hedef, uygun gemi yokken onaylı vagon-depo, LIFO depo-gemi, hak/kapasiteyle
  gemi-depo. Dolu depo/engelli yük/tek başarısız hedef tek başına kaybetme değildir.
- Kesin Journey kaybı yalnız normal hamle, kullanılabilir undo/doğrulanmış
  checkpoint ve açık devam sinyali yokken, değerlendirme kesin olduğunda oluşur.
  Yasal hamle bulunması gelecekteki çözülebilirliğin kanıtı değildir.
- Son izinli hamlenin otomatik etkileri tamamlanır; kazanma önce değerlendirilir.
  Tamamlanmamış sınırda kurtarma varsa seçenek sunulur; yoksa açık politikalar
  veya eksik veri belirsiz kalır, kesin durumda hamle tükenmesi kaybettirir.
- Eksik son gemi, eksik eşleştirme/grup/ayrılma, hedef aşımı ve bekleyen devam
  bilgisi kesin kaybetme üretmez. Endless'a Journey kazanma/kaybetme aktarılmaz.
- Won/lost oturumda taşıma, undo, checkpoint ve yaşam komutları reddedilir.
  gameWon/gameLost bir kez üretilir. Yeniden başlatma ve terminal checkpoint
  politikası belirlenmedi; otomatik yeniden aktifleştirme/ödül verilmez.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Undo güvenlik sözleşmesi

- Başarılı normal taşıma geçmişe girer; query, seçim/onay bekleme, ret ve
  pause/resume girmez. Başarılı undo güncel bakiyeden 1 tüketir; ret tüketmez.
- Dört yolda sahiplik, LIFO, kapasite/ağırlık, blocker ve vagon akışı snapshot'tan
  gelir. Hamle/tur geri yüklenir, version güncel +1 olur.
- Ayrılma bütün işlemi ve öncesini kapatır; manifest/FIFO korunur. Sonraki normal
  hamleler yalnız yeni sınıra kadar geri alınabilir.
- Geri taşıma hakkı undo'dan ayrıdır. İade kararı açık: güvenli teknik koruma
  güncel/snapshot minimumudur; restorasyon tüketilmiş hakları artırmaz.
- Checkpoint varsayılan kapalı; Journey, açık sonlu politika ve yetkilendirme
  gerekir. Aynı gerçek oturum/yapılandırma, yayımlanmış tek kullanımlı yetki,
  mevcut geçmişteki ata ve ayrılma sınırı doğrulanır. Nihai ekonomi belirlenene
  kadar açıkça sağlanan undo maliyeti geri sarılan hamle sayısından az olamaz.
  Bu korumalar nihai ürün ekonomisini karara bağlamaz.

GC-07 güncel Sort Puzzle şartnamesidir. Manuel gemi yerleştirme yaklaşımı
iptal edilmiştir; [karar kaydı](DECISIONS.md) eski varsayımları replaced/superseded
olarak korur. Tasarım onayı, tam motor davranışının uygulanması anlamına gelmez.

## Yük seçimi ve otomatik kabul

- Oyuncu erişilebilir vagon yüküne dokunur; uygun gemiye otomatik taşıma temel etkileşimdir.
- GS01: Tek uygun gemi otomatik hedef; birden fazla uygun gemide oyuncu seçer.
  Uygun olmayan gemi geçerli hedef olarak sunulmaz. Sabit bir öncelik veya
  dolmaya en yakın gemiyi kendiliğinden seçme kuralı yoktur.
- Oyuncu gemi içi hücre, koordinat, döndürme veya istifleme seçmez.
- Boyut tanımı kapasite tüketimini ve ağırlığı sağlar; bölümden gelir, rastgele üretilmez.
- Konteyner tüketimi pozitif ve tanımlı olmalıdır. Sabit üç boyut veya 1/2/3 kuralı yoktur.
- Kullanılan kapasite yüklü konteyner tüketimleri toplamıdır; kalan toplamdan kullanılanın çıkarılmasıdır.
- Yük boş kapasiteyi aşamaz; maksimum ağırlık ayrıca kontrol edilir. Tam sınıra ulaşma geçerlidir.
- Doluluk hedefi pozitif bölüm/gemi verisidir, toplam kapasiteyi aşamaz; varsayılanı
  toplam kapasitedir. Kullanılan birimler hedefe tam eşit olmalıdır. Hedefi aşan ama
  toplamı aşmayan kabulün politikası açık; `requiresPolicy` sonucu işlem yapmaz.
  Ağırlığın dolması tek başına yeterli değildir.
- Gemi dolduğunda ve ilgili bütün koşullar sağlandığında otomatik ayrılır.
  GC-04 `departReady` davranışı GC-05 atomik yükleme işleminden sonra uygulanır.
  Boş gemi ayrılmaz; eksik ek koşul ayrılmaya izin vermez.

## Gemi ve depo sınırları

- Üç sabit yükleme noktası; global en fazla üç aktif gemi.
- Gemi kuyruğu FIFO; ilk üç geminin güvenli önizlemesi kuyruğu tüketmez.
  Yerine koşula göre atlamadan kuyruğun başındaki gemi gelir.
- Eşzamanlı ayrılmaya uygun gemiler sabit yükleme noktası kimliği sırasıyla işlenir.
- Geçici depo LIFO'dur; bölümce belirlenen kapasiteden yükün tükettiği birimler düşülür.
- GS02: Uygun gemi yokken oyuncuya depo seçeneği sunulur; yük kendiliğinden depoya gitmez.
- GS03: Uygun gemi varsa depoya gönderme yasaktır.
- DP01: Depodan yalnızca son eklenen uygun yük, oyuncunun dokunmasıyla gönderilebilir.
  Yeni gemi geldiğinde yükler otomatik çıkmaz; diğer depo yüklerine doğrudan erişilemez.
- DP02: Uygun gemi yok ve depo doluysa taşıma reddedilir. Tek ret doğrudan kaybetme
  değildir; diğer ilerleme yolları/Future Move/yardımlar sonraki motorda değerlendirilir.
- DP03: Journey gemi sırası önceden belirlenir; Endless gemi sırası deterministik üretilir.
- DP04: Ayrılma sonrası yeni gemi mantıksal olarak hemen gelir; animasyon Core dışındadır.
- Gemiden depoya dönüş sınırlı hakla mümkündür; bağlı konteynerler geri alınamaz.
- Vagondan vagona normal taşıma kapalıdır.

GC-04 GS01 hedef sonuçlarını, önceden tanımlı FIFO'yu ve DP04 değişimini uygular.
GC-05 GS02/GS03 depo yürütmesini ve DP01/DP02 komutlarını uygular;
Endless üreticisi ve genel kazanma/kaybetme değerlendirmesi henüz yoktur.
Kapasitesi uygun gemi, tam kabul koşulları doğrulanmadan kesin hedef sayılamaz.
Filo düzeyinde checker yoksa koşul listesi boş olsa da `incomplete` döner.
Eksik değerlendirme `noTarget` değildir; depo izni oluşturmaz. Seçilmiş hedef
güncel snapshot'ta yeniden doğrulanır. Çok hedefte sıra hedef önceliği değildir.

### GC-05 taşıma ve LIFO kuralları

- Geçerli yollar: aktif/erişilebilir vagondan gemiye, vagondan depoya, deponun
  son yükünden gemiye ve aktif gemiden depoya sınırlı geri taşıma.
- Vagon-depo için tüm hedef değerlendirmesi kesin `noTarget`, yeterli kapasite
  ve açık `confirmStorage` gerekir. Seçenek sorgusu onay veya gerçekleşmiş hamle değildir.
- Uygun gemi veya eksik değerlendirme varken normal depo taşıması reddedilir.
- Depo kapasitesi CargoSize tüketim birimleridir; ağırlık sınırı veya sabit cargo
  adedi kuralı eklenmez. Yalnız en son eklenen cargo çıkarılır.
- Gemiden geri taşıma GS03'ten ayrı işlemdir. Bölümden gelen negatif olmayan
  `remainingRetrievals` başarıda bir azalır; ret/eksik değerlendirmede değişmez.
- Bağlı yük geri alınamaz veya tekli komutla taşınamaz. Grup durumu doğrulanamıyorsa
  işlem eksiktir; feature ID'lerinden örtük grup üyeliği uydurulmaz.
- Vagon-vagon, gemi-gemi, depo-vagon, aynı konuma tekrar taşıma, gelmemiş vagon,
  kuyruktaki gemiye yükleme ve ayrılmış manifestten taşıma desteklenmez.
- Kaynak/hedef, vagon akışı ve gemi ayrılma/FIFO değişimi tek atomik snapshot'tır.
  Hedefte son ret oluşursa ara kaynak kaldırma veya akış sonucu yayınlanmaz.
- Aktif/gelmemiş vagon, depo, aktif/kuyruk/ayrılmış gemiler arasında cargo ID'leri
  tekrarlanamaz; başarılı normal taşımada kimlik kümesi korunur. Ayrılmış cargo
  normal akışta yeniden kullanılamaz. Kaynak vagon metadatası tarihsel kalır.
- Yük kabulü geçerliyken ek ayrılma koşulu eksik/ret ise yük gemide kalır;
  ayrılma yapılmaz ve hazır olma sonucu bildirilir. Açık hedef aşımı kabulü erteler.
- Geçersiz komut aynı snapshot'ı korur. GC-05 taşıma katmanı sayaç tutmaz;
  GC-07 normal başarıyı sayar. Undo ve nihai oyun sonucu motoru henüz yoktur.

### Uygulanan filo ve ayrılma bütünlüğü

- Tam üç sabit ve benzersiz nokta vardır; her biri boş veya tek gemilidir.
- Yaşam durumu kuyruk/aktif/ayrılmış üyeliğinden türetilir; gemi aynı anda iki
  durumda veya iki noktada bulunamaz. Ayrılmış kimlik yeniden kuyruğa eklenemez.
- İşlem sırası opak nokta kimliklerinin `String.compareTo` sırasıdır; doğal sayısal
  sıralama veya gemi tercih kuralı değildir.
- Kapasite/ağırlık geçerli, yük boş değil ve hedef eşitse ek ayrılma koşulları
  değerlendirilir. Yapılandırılmış koşulun checker'ı yoksa hazır sayılmaz.
- Toplu ayrılma yalnız işlem başındaki hazırları işler; yeni gelenler aynı çağrıda
  yeniden değerlendirilmez. Her boşalan noktaya FIFO'dan en fazla bir gemi gelir.
- Kuyruk yoksa nokta boş kalır; gemi üretilmez, kazanma/kaybetme çıkarılmaz.
- Ayrılan gemi ve tam yük manifesti saklanır; ayrılma sonucu undo engelini bildirir.
- Başarısız işlem aynı filo snapshot'ını korur, kuyruk tüketmez, ayrılma kaydı eklemez.

## Vagon ve başlangıç verisi

- VG01: Birden fazla tren ve değişken sayıda vagon/yük desteklenir. Trenlerin sırası ve akışı bağımsızdır.
- VG02: Bütün vagonlar başlangıçta aktif veya yapılandırılmış aktif sınırla sıralı
  akış olabilir. Boşalan aktif vagon ayrılır; o trenin sıradaki tanımlı vagonu aktive edilir.
- VG03: Başlangıç düzeni yan yana/üst üste olabilir; bölüm verisinden gelir.
- VG04: Engellenen yükün renk/kategori/eşleştirme bilgisi görünürdür. Engel gizlilik değildir.
- VG05: Yalnızca mevcut doğrudan engelleyici dikkate alınır. A→B→C zincirinde A
  kaldırılınca B açılır; C, B kaldırılana kadar engellidir. İlişkisiz yükler etkilenmez.
- VG06: Engelli dokunuş taşımayı başlatmaz, kaynak/tur/hamleyi değiştirmez; doğrudan engel ID'si döner.
- Aktif olmayan vagon seçilebilir kaynak değildir. Kaynak tren/vagon ve sıra,
  tek yetkili iç içe sahiplik verisinden türetilir; çelişen kaynak metadatası reddedilir.
- Kendine referans, döngü, yinelenen/eksik veya vagon dışı engel referansı reddedilir.
- Çoklu doğrudan engelleyici üretim politikası açık; GC-03 yük başına en fazla birini destekler.
- Oyuncu vagonlara yük dizmez; başlangıç düzeni bölüm verisidir.
- Temel vagon yükleri otomatik gizlenmez; özel gizlilik davranışı eklenmez.
  Gemilerin gizli kabul koşulları/ipuçları ayrı sistemdir. Gelecekteki özel
  özellikler başlangıç verisinde belirlenir; sonradan rastgele üretilmez.
- Genel geometri vagon veya görsel düzen için kullanılabilir; gemi kabulü için zorunlu değildir.

## Hamle, geri alma ve kontrol noktaları

GC-07'de uygulanan oturum/hamle kuralları:

- Başlangıç `ready`, tur/hamle/sürüm 0. `StartGame` active; `PauseGame` yalnız active,
  `ResumeGame` yalnız paused durumunda geçerlidir. Yinelenen/geçersiz geçiş reddedilir.
- Normal dört taşıma yolunun her başarılı commit'i bir hamle ve bir tur ilerletir.
  Geri taşıma ayrıca bir özel hak tüketir. Vagon/gemi değişimi ikinci hamle değildir.
- Sorgular, hedef seçimi/depo onayı bekleme ve tüm retler hamle/tur/sürüm değiştirmez.
- Mod/sınır yapılandırmadadır; sınır yoksa kalan hamle null, varsa pozitif sınır
  eksi kullanılan hamledir. Son izinli taşıma tamamlanır, sonraki taşıma reddedilir.
  Bu sınır doğrudan kaybetme veya kazanma üretmez; GC-09 sonucu henüz yoktur.
- Başlatma/duraklatma/devam hamle veya tur tüketmez, başarılı durum değişikliği
  olarak sürümü bir artırır. Dolayısıyla ready v0→start v1→ilk taşıma v2 olur.
- Paused ve ready durumda bilgi/uygun hedef sorgulanabilir; taşıma yalnız active
  durumda yürütülür. Sorgu bir hareket onayı veya oturum başlatma komutu değildir.
- Her komut oturum kimliğini taşır; isteğe bağlı `expectedVersion` güncel sürümle
  eşleşmelidir. Token olmasa da kaynak ve seçilmiş hedef yeniden doğrulanır.
- Bir ret özgün GameState'i ve tüm hak/manifest/sıra/sayaçları korur. Saat/FPS,
  animasyon veya rastgele değer tur/sürüm kaynağı değildir.

Aşağıdaki undo/bekleme kuralları onaylı tasarımdır; GC-07 bunların motorlarını eklemez.

- Geçersiz hamle tur veya hamle hakkı tüketmez.
- Hamle sınırı bölüme göre değişebilir. Geri alma hakkı sınırlıdır.
- Gemi ayrılmasına neden olan hamle geri alınamaz.
- Geri alma bir hakkı tüketir ve önceki geçerli oyun durumunu geri getirir.
- Future Move iptali başarılıysa bir tur tüketir. Her ilerletilen bekleme turu,
  hamle sınırı olan bölümde bir hamle hakkı tüketir.
- Geri alma, kontrol noktası, bekleyen işlem, ayrılma ve sayaçların ayrıntılı
  işlem sırası henüz belirlenmemiştir; bu görevde varsayılan sıra kodlanmaz.

## Gemi kabulü ve eşleştirme

- GC-06 renk, kategori, anlamsal kelime, özellik ve birleşik koşulları uygular.
- Bir geminin birden fazla kabul koşulu olabilir; AND/OR bağı bölüm verisinden gelir.
  Çoklu referansta `acceptanceCombination` zorunludur; liste sırası örtük AND/OR değildir.
- Kelime ilişkileri anlamsaldır ve çevrimdışı, önceden hazırlanmış veriden değerlendirilir.
  Çevrimiçi yapay zekâ veya kelime eşleştirme API'si kullanılmaz.
- Bazı kabul koşulları ipuçlarıyla gösterilir. Gizli koşula uymayan yük reddedilir
  ve kısa ipucu sunulur.
- Renk eşleştirmesi ileride sembollerle de desteklenmelidir.

Uygulanan eşleştirme sözleşmesi:

- Renk/kategori/özellik/boyut/kavram ID'leri bölümün `MatchingCatalog` verisinde
  tanımlanır. Çevrilmiş metin, RGB, sabit üretim listesi veya çevrimiçi veri kullanılmaz.
- Anlamsal ilişki cargo kavramından hedef kavrama açık yönlü kayıttır. Aynı kavram
  dahil tanımsız ilişki eşleşmez; ters veya geçişli bağlantı kendiliğinden üretilmez.
- Özellik üyeliği ve boyut kimliği eşitliği; ağırlık ve boyut tüketiminde alt/üst
  sınır/aralık/eşitlik desteklenir. Sayısal uçlar dahildir; eşit uçlar eşitliktir.
  Karşılaştırma mevcut `num`/tamsayı verisiyle tamdır, örtük epsilon eklenmez.
- AND bütün, OR en az bir koşulu gerektirir. İç içe ifadeler desteklenir. Boş
  birleşik ifade geçersizdir; kuralsız gemi veya çoklu referansta eksik AND/OR
  tamamlanmamıştır. Hiçbiri varsayılan kabul anlamına gelmez.
- Eksik gerekli cargo alanı tamamlanmamıştır. Sağlanmış ama katalogda tanımsız ID
  veya geçersiz koşul referansı geçersizdir. Bu durumlar normal uyuşmazlıktan ayrılır.
  Eksik/geçersiz veri OR'daki başarılı veya AND'deki başarısız dalla gizlenemez.
- Gizlilik yalnız gösterimi etkiler. `playerView` sadece visible ifadeleri ve izinli
  hint ID'lerini; `playerResult` yalnız durum ve ipucu ID'lerini sunar. Domain veri
  yapıları oyuncu görünümü olarak doğrudan kullanılmaz. Sabit kullanıcı metni yoktur.
- `engine.check`, eksik/geçersizi `deferred` olarak mevcut kabul zincirine taşır;
  kesin hedef veya depo izni üretmez. Ayrıntılı durum/tanı `engine.evaluate` ile okunur.
- Fiziksel kapasite, maksimum ağırlık ve açık hedef aşımı politikası eşleştirmeden
  bağımsızdır; AND/OR bunları geçersiz kılamaz. Kaynak erişimi GC-05'te önce doğrulanır.

## Kazanma, kaybetme ve yardım

- Journey'nin temel kazanma hedefi bütün konteynerlerin gönderilmesidir; dönüşümde
  orijinal yüklerin tamamlanması köken bilgisi üzerinden takip edilir.
- Geçerli ilerleme yoksa kaybetme kontrolü yapılır. Önce tamamlanabilir bekleyen
  Future Move işlemleri değerlendirilir; yalnızca anlık taşıma yokluğu yeterli değildir.
- Kullanılabilir ve ilerleme sağlayabilecek yardım varsa oyuncuya kullanım seçeneği sunulur.
- Hiçbir geçerli yöntemle ilerleme mümkün değilse kaybetme gerçekleşir.
- Uygun hamleyi gösterme ve çözüme yönlendirme ayrı yardım türleridir.
- Ek geçici depo kapasitesi yardım olabilir; yalnızca mevcut bölüm/oturum için geçerlidir.
- Bütün temel bölümler ücretli yardım olmadan çözülebilir olmalıdır.
- Yayınlanan her bölüm çözülebilirlik kontrolünden geçer. Çözücü zaman aşımı,
  doğrudan çözülemezlik sonucu değildir.

Modlara özel kayıt ve oturum davranışı [GAME_DESIGN.md](GAME_DESIGN.md) belgesindedir.
