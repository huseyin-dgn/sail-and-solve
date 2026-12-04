# Değişiklik kaydı

## Final Core update (2026-12-03)

Fixed Chrome finite move exhaustion at startup, stale TR/EN copy and Endless Journey-only pause actions. Added real-engine solver/certificates, validated procedural development content/tools, checkpoint migration/archives and presentation handoff.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Added deterministic Endless gameplay and local resume, central player assistance/recovery, and configurable persistent Journey stars. Existing PRO-04B/C artwork and one-star completion unlock semantics remain.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Journey campaign and persistent progression (2026-12-03)

- Added validated immutable campaign/port/group/level and result/progress contracts,
  version compatibility, sequential unlocks, replay and best winning results.
- Bound actual central GameEngine sessions to profile-scoped attempt IDs; added
  opt-in explicit Journey time policy with controlled clock and safe rewind/expiry.
- Added serialized additive local completed-result saves, idempotent retry, stale
  owner rejection, unknown-field retention and corrupt/future-schema protection.
- Connected approved map/cards/HUD/pause/results to real campaign state; added
  save-error retry, confirmed exit, authorized checkpoint controls and next level.
- Added an eight-level development campaign reusing authored all-five-mechanic
  fixtures, real-command solution/persistence proofs and multi-level UI progression.
- Existing artwork, fixtures, SDK/dependencies and previous mechanics are retained.
  Validation evidence and complete task matrix are in TEST_STRATEGY.md. No GC-16.

## GC-14 - Cargo transformation recipes and lineage tracking

Validation: **492 Core tests (+56), 219 mobile tests (+20)**, clean analysis/format,
five responsive sizes and Android debug APK PASS. Physical-device testing was not
performed. Full task matrix: [TEST_STRATEGY.md](TEST_STRATEGY.md).

- Added immutable recipes/stations for instantaneous Merge, Split and Convert,
  explicit policies/costs, bounded output ownership and central matching validation.
- Added versioned atomic GameEngine transformation commands, deterministic fresh
  IDs, historical lineage/root tracking and strict variable-inventory validation.
- Added lineage-aware legal choices, root obligation completion and physical counts,
  safe rewind without rights refunds, existing departure/Future barriers and all
  five mechanics through supported paths.
- Added mobile station, valid-input highlight, multi-selection/preview, safe drag,
  visible output tokens and committed-event sprite animation with reduced motion.
- Added required-recipe independent and five-mechanic 24-root development profiles,
  real-command solutions, Core/mobile tests and responsive capture checks.
- Existing artwork, SDK/dependencies and prior level rules are preserved. Open
  production policies remain explicit; unsupported routes stay closed; GC-15 was not started at the GC-14 milestone; see the GC-15 section above.

## GC-13B.2 - Cargo Balance final integration and playable experience

Validation: 436 Core tests (+32), 199 mobile tests (+21), clean static analysis,
Dart format, five responsive captures and Android debug APK build PASS.
Physical-device testing was not performed. Detailed task matrix: [TEST_STRATEGY.md](TEST_STRATEGY.md).

- Enabled Consequence plus Cargo Balance through the existing atomic load paths.
- Added explicit vacancy policy for independent retrieval, preserving surviving
  regions and reservation sequences; depot reloads receive fresh assignments.
- Added compact public actual/projected/preview balance queries and departure hold.
- Added weight badges, two-axis summaries, optional details, cached drag forecasts,
  and bounded hull/deck tilt with reduced-motion support using existing sprites.
- Added independent and combined 24-cargo authored development profiles, wins,
  order-dependent recovery, configured loss, and Core/mobile integration coverage.
- Preserved GC-10/12 timing, group restrictions, history barriers, global FIFO,
  prior solvability proofs, and the user's approved UI/artwork commit.
- Production policies remain explicit/unresolved; GC-14 is not started.

## GC-13B.1 — Future Move ve Linked Cargo denge entegrasyonu

- Açık `balanceReservationOrder: CargoBalanceReservationOrder.issueSequence`
  seçimiyle gecikmeli konteyner/grup için otomatik bölge ve sıra rezervasyonu.
  Gemiye ait açık yükleme döngüsü kullanılır; üretim politikası varsayılanı yoktur.
- Gerçek manifest dengesi ile `FutureMoveState.projectedBalance(ship)` ayrıdır;
  kapasite/ağırlık ve bölge rezervasyonları aynı ledger'dan türetilir. İptal/hata
  canlı rezervasyonları kaldırır; tamamlanma aynı bölgeye çift saymadan yükler.
- İki/üç üyeli gruplar aynı veya farklı gemilere ID sırasıyla atomik dağıtılır;
  gecikmeli grup tek işlem olarak rezerve edilir ve tamamlanır. Bekleyen yükler
  gemileri tutar; bütün grup ve aynı tur yükleri bitince FIFO ayrılma değerlendirilir.
- Mevcut GC-10 tur/maliyet ve undo/checkpoint bariyerleri, normal grup restorasyonu,
  yasal hamle/sonuç değerlendirmesi ve manifest bütünlüğü korunur.
- 31 yeni test dahil 404 Core testi başarılı; Core statik analizi temiz.
- Consequence denge birleşimi, gelişmiş geri taşıma, mobil/animasyon, oynanabilir
  denge bölümü, üretim toleransları ve GC-14 uygulanmadı. GC-10 iptal ekonomisi ve
  GC-12 grup maliyeti/depo/geri alma politikaları açık kalır.

## GC-13A — Cargo Balance Core temeli

- Dört mantıksal bölge, açık deterministik yükleme döngüsü ve ayrı ön/arka,
  sol/sağ mutlak ağırlık toleransları; geçersiz yapılandırmalar reddedilir.
- Gemi veya bölüm varsayılanı ile etkinleştirme; konteyner kimliğine bağlı
  değişmez atamalar, manifestten türeyen bölge/eksen ağırlıkları.
- Normal GameEngine/CargoTransfers yüklemesi, dengeye bağlı ayrılma, FIFO/manifest,
  başarısız işlem atomikliği ve normal undo/checkpoint bütünlüğü korundu.
- Cargo Balance ile Future Move, Linked Cargo ve Consequence birleşimleri ve
  denge etkin gemiden geri taşıma güvenle engellenir; kapalı bölümler korunur.
- 24 yeni test dahil 373 Core testi başarılı; Core statik analizi temiz.
- GC-13B'ye kalanlar: denge rezervasyonları, grup dağıtımı, birleşik Consequence,
  gelişmiş geri taşıma, mobil göstergeler/eğilme animasyonları, oynanabilir denge
  geliştirme bölümü ve gelişmiş mekaniklerin birleşik testleri. Üretim sırası veya
  toleransı belirlenmedi; mobil/görsel dosyalar değiştirilmedi.

## GC-12 — Linked Cargo ve atomik grup transferi

GC-12: LinkedCargoGroup/Rules/Cost/Configuration, tam hedef dağılım sorgusu ve sürümlü TransferCargoGroup komutu eklendi. 2–3 üye aynı/farklı gemilere atomik taşınır; ortak kapasite/ağırlık ve mevcut kabul kuralları uygulanır. Future Move grup ledger/rezervasyon/iptal/tamamlanması, Consequence erişim kontrolü, bütün grup undo/checkpoint ve yasal hamle sayımı eklendi. Mobil zincir, ortak seçim, dağılım penceresi, grup drag ve animasyon eklendi. Onaylı ekran tasarımları ve kullanıcı PRO-03 dosyaları korunur; yeni bağımlılık/grafik yoktur.

## GC-11 — Consequence

- İki bağlı alan, erişilebilir global gemi noktaları ve ortak/ayrı LIFO depolar.
- Açık maliyetli, yön kontrollü atomik doğrudan gemi veya sınırsız nokta geçişi.
- Alan farkındalıklı sorgular/sonuçlar, Future Move ve snapshot restorasyonu.
- Aynı mevcut sprite'larla geliştirme sahnesi, alan odağı ve vurgulanan transfer hedefi.
- Geçersiz sürükleme sonrası rebuild'de jest biletinin açık kalması düzeltildi.
- Kullanıcı tasarımları, üretim bölümleri ve GC-10'un açık politikaları korundu.

## GC-10 — Future Move

- Merkezi GameEngine'de gecikmeli taşıma, kaynak kilidi, gemi kapasite/ağırlık rezervasyonu.
- Deterministik tamamlanma, limitli bekleme ve açık maliyetli iptal.
- Güvenli pending sorguları, sonuç değerlendirmesi ve rewind sınırı.
- Ayrı geliştirme örneği, arena saat/kilit/rezervasyon/bekleme/iptal göstergeleri.
- Kullanıcı grafikleri/menüleri ve normal bölüm kuralları korundu.

## Unreleased — PRO-02

- Aynı-vagon çoklu bloker desteği, tüm kenarlarda Kahn döngü doğrulaması;
  mevcut kaynak/üyelik/transfer modeli ve tek yetkili GameState korundu.
- Doğrulanmış ArenaLayout/Placement, farklı footprint/yükseklik/yönelim, düzensiz
  kısmi örtüşme, ayrı gövde hit testing ve tek yakınlaştırılabilir rıhtım.
- Jest başlangıcında sürümlü ticket, güncel Core doğrulaması, tek commit,
  güvenli iptal/eski hedef ve depo onayı. LIFO, retrieval, FIFO, manifest ve undo korundu.
- Minimal HUD/sabit dock-depo ve kompakt pause paneli; tap/list seçim alternatifi.
  PRO-01 bölüm/ekranı classic seçeneğinde korunur.
- 12/24/36 yüklü üç örnek gerçek 12/24/36 komutta kazanılır; basit örnek
  sürükleyerek tamamlanır. 9 yeni Core + 46 yeni mobil test; toplam 245/144 PASS.
  Statik analiz temiz, web debug derlemesi başarılı.
- Kullanıcı V1–V6.1 tasarımları commit dışında korunur. Rehberde çalışma sırasında
  gelen değişiklik de korunmuştur. auth import sıralaması ayrı patch'tedir.
- Yeni bağımlılık/SDK, üretim içerik, nihai sprite, vagonlar arası fizik veya
  GC-10–GC-14 yoktur. Chrome/gerçek cihaz oynanışı yapılmadı; push yapılmadı.

## Unreleased — PRO-01

- İlk gerçek oynanabilir geliştirme limanı: 32 konteyner, dört vagon, üç nokta,
  sekiz gemi, FIFO/LIFO, matching, kapasite/ağırlık, sınırlı undo/geri taşıma.
- GameEngine otoritesine bağlı HarborSession; sürümlü seçim, animasyon girdi
  kilidi, yeni oturumla restart, pause/resume ve güvenli menü dönüşü.
- Ayrı çizilen konteyner/gemi/vagonlar, event tabanlı görsel hareketler,
  güvenli HUD ve GC-09 kazanma/kaybetme/kurtarma ekranları; iki dil.
- Journey bölüm ekranında açık geliştirme girişi. Karşılama/rehber/mod tasarımı
  korunur; üretim bölümü, ilerleme veya ödül uydurulmaz.
- 33 yeni, toplam 93 mobil test PASS; 33 hamlede gerçek komut ve widget çözümü.
  Genel ve Core analiz temiz. Core kaynağı/yeni bağımlılık/SDK değişikliği yok.
- Debug web derlemesi başarılı; Chrome otomasyonu policy tarafından reddedildi.
  Gerçek Chrome oynanışı veya cihaz doğrulaması raporlanmaz.
- Kullanıcı tasarımları commit dışında; UI düzeltmeleri ayrı inceleme patch'inde.
  Ayrıntılar [PROTOTYPE.md](PROTOTYPE.md). GC-10 başlatılmadı, push yapılmadı.

## Unreleased — GC-09

- GC-09.01–GC-09.12: başlangıç kimlik envanteri, Journey kazanma/ek hedef,
  anlık yasal dört-yol taşıma, kurtarma/belirsizlik ve kesin kaybetme değerlendirmesi.
- GameOutcome, GameLegalMoves, GameRecoveryOptions ve yerelleştirilebilir enum
  nedenleri; GameState/GameQueries/GamePlayerView/GameCommandResult bağlantısı.
- Başarılı merkezi komutlar ve undo/checkpoint sonrasında değerlendirme; son hamlede
  kazanma önceliği. Won/lost terminal güvenliği ve tek gameWon/gameLost olayı.
- Checkpoint kurtarması saf policy authorize/maliyet doğrulamasıyla belirlenir;
  yapısal sorgular yan etkisiz kalır. Gelecek hedef/yardım/bekleyen devam için
  açık callback sınırı var; sahte mekanik veya solver yoktur.
- 55 yeni, toplam 236 Core testi; GC-01–GC-08 regresyonları güncellendi. Dokuz belge
  ve prototip public API notları güncellendi. Yeni bağımlılık/SDK/UI değişikliği yok.
- Son gemi/boş başlangıç hedefi, Endless bitişi, süre, ekonomi ve ödül politikaları
  açık bırakıldı. Başlangıç commit'i c39ef66; GC-10/görsel sahne başlatılmadı.


GC-09 doğrulaması: 236 Core testi ve 1 mobil bağlantı testi PASS; Core statik
analizi temiz. Genel analizde 6 önceden mevcut mobil info var; kullanıcı UI
çalışması değiştirilmedi (172 başlangıç dosyasında hash farkı yok). Push yapılmadı.

## GC-08 ve önceki aşamaların tarihsel kaydı

## Unreleased — GC-08

- GC-08.01–GC-08.12: merkezi UndoCommand, haklar, snapshot paylaşan geçmiş;
  dört yolun sahiplik/LIFO/kapasite/ağırlık/blocker/vagon ve hamle/tur restorasyonu.
  Sürüm daima +1; ret özgün state'i korur.
- Ayrılma bütün işlemi ve önceki geçmişi kapatır; manifest/FIFO korunur.
  Sonraki normal hamleler yeni sınıra kadar geri alınabilir.
- Journey için varsayılan kapalı, açık sonlu/yetkilendirilmiş CheckpointPolicy;
  tek kullanımlı yetki ve oturum/configuration/ata/sınır kontrolü. Eski undo/
  geri taşıma hakları veya restore kullanımı snapshot'tan geri kazanılmaz.
- Yeni üç komut ve ilk restorasyondan sonraki TransferCargo sürüm ister.
  GameQueries/oyuncu görünümü, sonuç ve olaylar genişletildi; dokuz belge güncellendi.
- 42 yeni, toplam 181 Core testi ve 1 mobil bağlantı testi başarılı. Core fatal-infos
  analizi temiz; mevcut UI patch'lerinde 5 analiz info'su var.
- Yeni bağımlılık/SDK/UI/görsel değişikliği yok. Checkpoint ürün politikaları ve
  geri taşıma iadesi açık; teknik korumalar nihai ekonomi kararı değildir.
  Başlangıç Core commit'i edbb86b; GC-09 başlatılmadı, push yapılmadı.

## Unreleased — GC-07

- GC-07.01–GC-07.12: tek CargoTransferState'i doğrudan içeren GameState,
  doğrulanmış GameConfiguration, merkezi GameEngine ve ayrı GameQueries.
- Start/Pause/Resume/TransferCargo komutları; session ve isteğe bağlı sürüm kontrolü,
  seçim/depo onayı/ret ile gerçekleşmiş başarı ayrımı. Query ve ret eski state'i korur.
- Başlangıç turn/movesUsed/version 0; normal başarılı dört taşıma yolunda hamle/tur
  ve sürüm +1. Yaşam değişiminde yalnız sürüm; sınırsız/pozitif sınırlı hamle desteği.
- Mevcut CargoTransfers/gerçek matching/TrainFlow/ShipFlow yeniden kullanıldı;
  otomatik akışlar ikinci kez çalıştırılmaz. Manifest, haklar, undo engeli ve
  deterministik değişmez sonuç olayları korunur. Sınır tükenmesi sonuç kararı değildir.
- Oyuncu için güvenli hedef/gemi/arena query projeksiyonları; gizli kabul verisi
  sızmaz. GC-06 başlangıç/runtime kimlik/ref doğrulayıcıları ortak kullanıma açıldı.
- Dokuz ilgili belge güncellendi; yoğun arena için gelecekte çoklu bloker ihtiyacı
  kaydedildi. Yeni düşük cargo/kat limiti veya görsel fizik kuralı eklenmedi.
- 21 yeni testle toplam 139 Core testi ve hedefli 1 mobil bağlantı testi başarılı;
  `dart analyze --fatal-infos` temiz.
- Yeni bağımlılık, SDK veya mobil/UI değişikliği yok. Undo/sonuç, bekleme/rezervasyon,
  Journey/Endless zaman/üretim ve görsel sahne uygulanmadı; açık politikalar korundu.
- Başlangıç commit'i `9bf22b0`; GC-08 başlatılmadı, push yapılmadı.

## Unreleased — GC-06

- GC-06.01–GC-06.10: M01 renk, M02 kategori, M03 çevrimdışı yönlü anlamsal
  kavram, M04 özellik/boyut/ağırlık, M05 açık ve iç içe AND/OR eşleştirme motoru.
- Değişmez MatchingCatalog/MatchCondition/MatchExpression/SemanticRelation;
  Ship.acceptanceCombination ile çoklu referansta açık all/any ilişkisi.
- Dahil sayısal sınırlar ve tip güvenliği; eksik/geçersiz veri normal uyuşmazlıktan
  ayrılır. Tanımsız semantik ilişki türetilmez, üretim içerik listesi sabitlenmez.
- CargoMatchingEngine.check mevcut ShipTargets/ShipFlow/CargoTransfers kabul
  bağlantısına bağlanır; fiziksel kapasite, atomiklik, LIFO/FIFO, hak/grup güvenliği korunur.
- Gizli/hinted kurallar her zaman değerlendirilir; güvenli oyuncu görünümü/durum/
  hint referansları ayrıldı. Tam GC-17 yardım motoru ve sabit kullanıcı metni yoktur.
- İlgili dokuz belge ve gelecekteki profesyonel 2.5D casual liman görsel yönü
  güncellendi. Yaklaşık beş kat örneği üst sınır/oyun kuralı yapılmadı; grafik üretilmedi.
- 22 yeni testle toplam 118 Game Core testi ve hedefli 1 mobil bağlantı testi
  başarılı; `dart analyze --fatal-infos` temiz.
- Yeni runtime bağımlılığı, SDK/mobil/UI değişikliği veya dış servis yok. Hedef
  aşımı/Cargo Balance/grup ve diğer açık mekanikler korunur; GC-07 başlatılmadı.
- Başlangıç commit'i `1b8d37a`; push yapılmadı.

## Unreleased — GC-05

- GC-05.01–GC-05.15: `CargoTransferState` ve üyelikten türetilen konumlar; bütün
  sistemlerde cargo ID/boyut doğrulaması, makbuz sahipliği ve taşımada kimlik korunumu.
- `CargoTransfers.options/execute`, sade kaynak/hedef komutu ve sonuçları:
  vagon-gemi, vagon-depo, depo-gemi ve sınırlı gemi-depo atomik taşımaları.
- Mevcut TemporaryStorage sorguları genişletildi; değişmez `StorageFlow.push/pop`,
  CargoSize kapasitesi, LIFO ve açık depo onayı. Uygun gemi varken normal depo yasak.
- GC-03 kaynak kaldırma/vagon akışı ve GC-04 kabul/ayrılma/FIFO birleştirildi;
  ara ret aynı özgün state'i korur, hak tüketmez ve olay yayınlamaz.
- Başarılı geri taşımada bölümden gelen bir hak tüketilir; genel undo değildir.
  Güvenilir grup callback'i olmadan cargo bağımsız varsayılmaz; linked tekli taşınmaz.
- Ayrılmış manifest, yeni erişilebilir cargo, vagon/gemi değişimleri ve undo engeli
  korunur. Yeni gemi depoyu otomatik boşaltmaz. Hedef aşımı politikası açıktır.
- Dokuz ilgili belge güncellendi. 26 yeni testle toplam 96 Game Core testi,
  hedefli 1 mobil bağlantı testi başarılı; `dart analyze --fatal-infos` temiz.
- Yeni runtime bağımlılığı, SDK veya mobil uygulama değişikliği yok. Tam matching,
  grup, GameState/tur, undo ve kazanma/kaybetme motorları uygulanmadı.
- Başlangıç commit'i `68c16b2`; GC-06 başlatılmadı, push yapılmadı.

## Unreleased — GC-04

- GC-04.01–GC-04.14: mevcut Ship/ShipCapacity/LoadingPoint genişletildi;
  üç sabit nokta, üyelikten yaşam döngüsü, veri odaklı doluluk hedefi ve filo doğrulaması.
- Kapasite adayları/tam kabul hedefleri ayrıldı; tekli otomatik/çoklu oyuncu seçimi,
  eksik değerlendirme ve güncel hedefi yeniden doğrulama eklendi. GC-06 motoru yoktur.
- Değişmez FIFO, güvenli ilk üç önizleme, aktivasyon ve dış tanım ekleme;
  geçerli ayrılmada anlık replacement, ID sıralı sonlu toplu işlem ve boş kuyruk desteği.
- Ayrılan geminin tam manifesti/undo engeli bilgisi korunur. Ek ayrılma koşulları
  checker bağlantısı taşır; Cargo Balance veya rezervasyon algoritması uygulanmadı.
- Hedef üstü/toplam içi yük kabulü açık politika olarak `requiresPolicy` ile korunur.
- Dokuz belge güncellendi; 21 yeni davranış testiyle 70 Game Core testi geçti.
  Hedefli 1 mobil bağlantı testi geçti; kökte `dart analyze --fatal-infos` temiz.
- Yeni bağımlılık ve mobil uygulama değişikliği yok. Global transfer/depo komutları,
  UI/oynanabilir sahne ve GC-05 başlatılmadı. Başlangıç commit'i `3eecd4d`.

## Unreleased — GC-03

- Mevcut Train/Wagon genişletildi: çoklu tren, kanonik kaynak/sıra, yaşam durumu,
  yapılandırılmış tüm-vagonlar/sıralı akış, başlangıç anchor/kat verileri.
- VG01–VG06 doğrudan engel sorguları, deterministik grafik doğrulaması,
  kaynak kaldırma snapshot'ı, yeni erişilebilirler ve kimlik-only kaldırma makbuzları.
- GS01–GS03 ve DP01–DP04 tasarım onayları kaydedildi; gemi/depo yürütme
  motoru, FIFO, global taşıma ve tur motoru uygulanmadı.
- Çoklu doğrudan bloker ve özel gizli temel yük davranışları açık/sınırlı;
  görünür engellenen yüklerin özellikleri gizlenmez. Önceki farklı varsayımlar
  karar kaydında geçmişleri korunarak değiştirildi.
- Sayı/tüketim sorguları ve ilgili yeni testler; CargoSize/gemi/depo/public paket regresyonları korundu.
- Yeni runtime bağımlılığı veya mobil UI değişikliği yoktur.
- Takip edilmeyen, referansı/çalışan süreci olmayan tek kullanımlık
  `build/revise_gc02_docs.py` kaldırıldı; başka build/kullanıcı dosyasına dokunulmadı.
- Başlangıç commit'i `26daa0a`; sonraki aşamalar başlatılmadı.

## Unreleased — GC-02 Revised

- Ürün temeli otomatik yüklemeli Sort Puzzle olarak düzeltildi. GC-01 manuel
  gemi yerleşimi/döndürme/istifleme varsayımları karar kaydında replaced/superseded olarak işaretlendi.
- CargoSize tabanlı kapasite/ağırlık; genişletilmiş kelime/özellik metadatası;
  gemi/depo türetilmiş toplamları ve temel tutarlılık doğrulaması.
- Saf kabul doğrulaması, anlamlı ret/bekleyen eşleştirme sonuçları, öncelik
  seçmeyen aday değerlendirmesi ve değişmez tek-gemi snapshot yüklemesi.
- Vagon kaynak/görünürlük/engel bildirimleri; genel geometri yardımcı kullanımda korundu.
- Dokuz belge ve yeni/değişen birim testleri. Yeni bağımlılık veya UI değişikliği yok.
- GC-03 erişim motoru, GC-04 kuyruk/ayrılma, GC-05 depo komutları, GC-06 tam
  eşleştirme ve özgün mekanik motorları uygulanmadı.

GC-01'in aşağıdaki tarihsel kaydı korunur; güncel model/kurallar yukarıdaki
revizyon ve diğer güncel belgelerden okunmalıdır. Başlangıç commit'i `3065a0e`.

## Unreleased — GC-01

### Eklenenler

- Kesinleşmiş temel kurallar, GM01–GM05, eşleştirme, Journey/Endless, yardım
  ve çözülebilirlik şartlarının dokümantasyonu.
- `GAME_DESIGN`, `GAME_RULES`, `GAME_MECHANICS`, `ARCHITECTURE`, `LEVEL_FORMAT`,
  `TEST_STRATEGY`, `DEVELOPMENT_ROADMAP`, `DECISIONS` ve bu değişiklik kaydı.
- Saf Dart domain kimliği, ızgara boyutu/koordinatı ve 90 derece yönelimleri;
  konteyner özellik/verisi, tren/vagon, gemi/kapasite/yükleme noktası, geçici
  depo, oyun modu ve zorluk tanımları.
- Runtime değer doğrulaması, değişmez koleksiyon snapshot'ları ve kimlik bütünlüğü testleri.
- Açık kararlar ve Consequence sınırsız bekletme riski.

### Korunanlar ve sınırlar

- `gameCorePackageName` ve public paket giriş noktası korunur; domain tipleri ek olarak export edilir.
- Yeni bağımlılık veya Flutter/Flame/platform erişimi yoktur.
- Mobil uygulama ekranları ve mevcut kullanıcı verisi değiştirilmez.
- Motor, taşıma, kuyruk algoritması, fiziksel çözüm, zamanlayıcı, eşleştirme,
  dönüşüm, bölüm üretimi/çözücüsü veya sayısal denge/ekonomi kuralları uygulanmaz.
- Gerekli analiz/test sonuçları çalışma raporunda belirtilir; belgelenmiş ürün
  davranışları uygulanmış motor özellikleri olarak raporlanmaz.

## Önceki temel

GC-01 başlangıcı: `7f1ee13` (Phase 1C uygulama, dil desteği, mod navigasyonu
ve geçici marka kimliği). Önceki rapor: 40 mobil test ve temiz analiz. Bu,
GC-01 sırasında aynı mobil matrisin yeniden çalıştırıldığı anlamına gelmez.
