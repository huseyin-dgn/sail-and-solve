# Sail & Solve — Geliştirme yol haritası

## GC-39 final local delivery (2026-12-06)

Eight subtasks **8 PASS / 0 PARTIAL / 0 FAIL / 0 BLOCKED** locally. 112 unique Dart tests, 111 SQL assertions, Android debug/Web release/Docker AOT, actual admin and remote browser flows, separate manual bundled Journey win/reload, 16-table restart/isolated restore with nonempty draft, and original policy cleanup verified. Earlier automated bundled browser timeout retained; no single pristine full browser run claimed. 206 art / 45 HD and first 24 migrations preserved per recorded integrity evidence. [Report](GC39_REMOTE_CONFIG.md), [evidence](verification/gc39/README.md). Production/admin MFA/TLS, physical devices, provider/legal/portable-recovery gates remain open. Next: GC-33 Final, Final Design (including content), GC-35, GC-36. This supersedes earlier GC-39 pending statements.

## GC-39 remote configuration and content candidate (2026-12-05)

Candidate only; local runtime acceptance not yet established. See [GC-39 candidate](GC39_REMOTE_CONFIG_CANDIDATE.md) for bounded config revisions, admin roles, operational pause gates, verified downloadable content and remaining tests. Prior provider/platform/legal/recovery release gates remain open. No production deployment or subsequent work.

## GC-38 notification delivery (2026-12-05)

Eight tasks: **6 PASS / 2 PARTIAL / 0 FAIL / 0 BLOCKED**. Candidate retained; migration 024 additive, preferences/consent default OFF, encrypted session-bound push registration, bounded friend-event claims/FCM v1 mock adapter, quiet/TTL/quota/cleanup and held-account/session cleanup implemented and locally verified. Fixed API-37 compile requirement and OFF-state reconciliation after preference reset/restore. **54 unique Dart tests (25 backend + 29 mobile), 89 SQL assertions**, clean analysis/20-file format, Android debug/Web/Docker AOT, Chrome unsupported Web with zero permission/token requests, non-empty registration restart and isolated restore PASS. First 23 migrations, HEAD/index and all 206 existing art / 45 HD hashes preserved; new notification vector intentional. [Report](GC38_NOTIFICATIONS.md), [evidence](verification/gc38/README.md). Physical native permission/reminder delivery, actual Firebase/APNs setup/delivery, iOS build, production scheduler, hosted CI and prior release gates remain unverified; provider flags remain disabled. No commit/push/deployment or GC-39 work. Earlier candidate notes are historical.

## GC-38 notification candidate (2026-12-05)

Candidate patch only, no runtime acceptance yet. See [GC-38 candidate](GC38_NOTIFICATIONS_CANDIDATE.md). Existing GC-37 acceptance and GC-33/34 production gates unchanged. Live push disabled by default; dependency lock, local validation and physical/provider setup remain to be verified.

## GC-37 social completion (2026-12-05)

Eight local subtasks **8 PASS / 0 PARTIAL / 0 FAIL / 0 BLOCKED**. The supplied invite-only candidate was preserved and validated: additive migration 023, bounded request/block graph, existing authoritative friends ranking, TR/EN UI/session fencing and held-account privacy cleanup. **49 unique Dart tests** (26 backend + 23 mobile), **73 SQL assertions**, clean scoped format/analysis, Android debug/Web release/Docker AOT, actual A/B Chrome phases, non-empty graph restart and isolated restore PASS. Original 22 migrations, HEAD/index, 206 art assets and 45 HD subset preserved. [Technical report](GC37_SOCIAL_SYSTEM.md), [evidence and remaining gates](verification/gc37/README.md). Physical platforms, hosted CI, production social load and prior GC-33/34 legal/provider/portable-recovery gates remain open; no production monetization acceptance. No commit/push/deployment or GC-38 work.

## GC-34 security and data protection (2026-12-05)

GC-34.01–14: **6 PASS / 8 PARTIAL / 0 FAIL / 0 BLOCKED**, with local technical implementation and explicit platform/operational/legal gates. Additive migrations 017–022 harden live-session RPC authorization, pseudonymous financial closure, safe exact archival, bounded reconciliation and existing-right settlement. Native credential migration, API deadlines/admission, privacy-aware logs, dependency/secret checks and CI security were added without rewriting gameplay or changing graphics. Current unique evidence is **464 Dart tests (53 backend + 409 mobile + 2 real integration), 61 SQL assertions and 4 Python tests**; overlapping reruns and historical suites are not added. The [technical report](GC34_SECURITY_DATA_PROTECTION.md) and [verification index](verification/gc34/README.md) distinguish tested local paths from physical devices, hosted CI, production ingress, independent key recovery, legal policy and real provider blockers. Real payments/ads remain disabled. No commit/push, deployment or GC-35 work. Earlier stage entries below are historical.

Final delivery reconciled preserved logs without repeating successful suites: Android debug/release, Web release, Docker AOT/restart, actual Chrome closure and isolated migration-022 restore PASS; static analysis/format clean; 206/206 graphics and 45/45 HD unchanged; HEAD/index preserved and secret checks have zero findings within their stated scope. Production retention/refund policy, provider activation, external ingress, portable key recovery, physical platforms, capacity growth and hosted CI remain explicit release gates. GC-37 and subsequent stages were not started.

## GC-33-FIX local completion (2026-12-05)

Current-run verification: **442 Dart tests (38 backend + 402 mobile + 2 real store/cloud), 24 SQL assertions**, clean analysis/format, Android/Web/Docker builds and actual financial restart persistence PASS; 45/45 HD and 206/206 total art hashes unchanged. Previous suite totals are not added again. The [completion report](GC33_FIX_COMPLETION.md) records additive encrypted Play recovery/key rotation, shared authenticated ad/IAP endpoints, signature-authenticated callback/OIDC RTDN contracts, native controller/UI connections and targeted local verification. GC-33 remains 1 PASS / 8 PARTIAL / 1 BLOCKED: production provider activation, native/provider association and Apple verification are not established. Runtime fixture providers are rejected; shipped capabilities and real payments/ads stay disabled. Existing GC-32/33 evidence below is historical and is not counted again. Legal retention/capacity redesign and GC-34+ were not started.

## GC-32 / GC-33 update (2026-12-04)

Verification: 1047 native + 63 Chrome = 1110 Dart tests, including 399 full mobile regressions; 26 SQL assertions; actual Chrome store and Docker restart; static analysis and Android/Web/Docker builds PASS; 45/45 graphics hashes unchanged. GC-32 store/server economy has local beta acceptance; GC-33 is PARTIAL with real provider/platform paths disabled and Apple verification BLOCKED. The existing one-currency personal economy and all graphics remain intact. The [20-task delivery matrix](GC32_GC33_STORE_MONETIZATION.md) distinguishes genuine Core/local Auth/API/Postgres evidence from signed/provider fixtures, builds and untested physical/sandbox/hosted readiness. Financial retention, provider credentials/verification/reconciliation and privacy operations block production monetization. No live payment/ad, commit/push, deployment, GC-34/35/36/37-39 or final design work.

## GC-29-GC-31 update (2026-12-04)

Local Supabase Auth, private CAS cloud backup and opt-in server-replayed Endless beta leaderboard are implemented. Verification: 1030 native + 61 Chrome Dart tests, 14 SQL assertions, 386/386 mobile regressions at concurrency 2, Android/Web/Docker builds and actual Chrome account/cloud/rank flow. All 18 subtasks, evidence, bounded policies and NOT_TESTED platforms are recorded in [the delivery report](GC29_GC31_AUTH_SYNC_LEADERBOARD.md). Existing offline gameplay/art remain intact. This supersedes older statements that GC-29 has not started. No hosted deployment, paid service, commit/push, GC-32 or design work.

## GC-26–GC-28 güncellemesi (2026-12-04)

Sürümlü 39 bölümlük beta içerik paketi, günlük görev/ödül sistemi ve gerçek ses/müzik/haptic altyapısı geliştirme kapsamında uygulandı. Mevcut sekiz Journey bölümü ve Quayside HD grafikleri korundu. 36 alt görevin kabul matrisi, doğrulama sonuçları ve fiziksel cihaz sınırları [teslim belgesinde](GC26_GC28_CONTENT_DAILY_AUDIO.md) kayıtlıdır. Önceki “GC-26 başlamadı” ve ses altyapısının bulunmadığı ifadeleri bu güncelleme geçersiz kılar. Nihai ticari denge, soundtrack ve grafik tasarımı açık kalır. GC-29 başlatılmadı; commit/push yapılmadı.

## GC-21–GC-25 update (2026-12-04)

GC-21 player XP/levels, GC-22 achievements, GC-23 single-currency wallet and real paid hint, GC-24 rewards/claims, and GC-25 Endless scoring/personal records have development technical acceptance. All 48 subtasks, policies, migration, atomic save/retry behavior, limits and verification are recorded in [the progression/economy handoff](GC21_GC25_PLAYER_PROGRESSION_ECONOMY.md). Production economics and final graphic design remain open; existing Quayside HD graphics are preserved. GC-26 has not started. This update supersedes older statements that economy/progression are unavailable.

## Final Core update (2026-12-03)

FIX-01/02, GC-18/19/20/20E/20V have technical development acceptance under documented budgets. The verified pack is separate from the existing campaign. Production balance/content and visual redesign remain future decisions.

See [final technical handoff](FINAL_CORE_HANDOFF.md) and [presentation contracts](GAMEPLAY_PRESENTATION_CONTRACT.md) for exact scope, tests, limits and open decisions. This supersedes older availability and lifetime-record-limit statements below.

## GC-16 / GC-17 / GC-17S update (2026-12-03)

GC-16, GC-17 and GC-17S are technically accepted within documented development limits. Archival compaction/device profiling remain open. GC-18/GC-19/GC-20 have not started.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? Journey campaign integration

The campaign model/catalog, sequential progression, actual terminal results,
owner-isolated completed-result persistence, replay, limits and existing Journey
map/level/play/result flow are implemented. Two development ports and eight authored
levels prove all five mechanics with real commands; production content volume and
final difficulty remain open. Current validation and all 35 subtasks are recorded
in TEST_STRATEGY.md. This section supersedes older statements that GC-15 is unstarted.
GC-16 has not been started. No SDK/dependency changes, new assets, cloud services,
general solver, generator, hints, economy or live-session persistence are included.

## GC-14 - Cargo Transformation implementation

Validation: **492 Core tests (+56), 219 mobile tests (+20)**, clean analysis/format,
five responsive sizes and Android debug APK PASS. Physical-device testing was not
performed. Full task matrix: [TEST_STRATEGY.md](TEST_STRATEGY.md).

Merge/Split/Convert, typed recipe/station configuration, immutable lineage,
versioned atomic commands, matching, Future/Consequence/Linked/Balance integration,
explicit safe rewind, legal choices and lineage-aware outcomes are implemented.
The mobile station provides read-only selection, recipe preview, valid-input
highlight, source-safe dragging, visible output bay and event-driven sprite animation.

Two authored 24-root profiles cover independent transformation and all five
mechanics. Their real-command walkthroughs include required recipes and actual
manifest wins. Existing level rules and artwork are unchanged. Current checks and
subtask acceptance are recorded in TEST_STRATEGY.md. Earlier milestone statements
below are historical. GC-15 was outside GC-14; see the current GC-15 section above.

## GC-13B.2 - Final integration scope

Validation: 436 Core tests (+32), 199 mobile tests (+21), clean static analysis,
Dart format, five responsive captures and Android debug APK build PASS.
Physical-device testing was not performed. Detailed task matrix: [TEST_STRATEGY.md](TEST_STRATEGY.md).

Consequence balance loading, holding/direct routes, explicitly configured
independent retrieval/reload, compact public balance/forecast queries, mobile
weight/axis indicators, drag forecasts, and bounded reduced-motion-aware hull
animation are implemented using the GC-13A/B.1 engine. Two 24-cargo development
profiles exercise independent balance and Balance + Future Move + Linked Cargo +
Consequence with authored real-command solutions. Existing levels are unchanged.

Current verification evidence and acceptance boundaries are recorded at the top of
TEST_STRATEGY.md. Older milestone statements below describe their original state.
GC-14 is not started; production policy decisions listed in DECISIONS.md remain open.

## GC-13B.1 — Tamamlanan gelişmiş Core entegrasyonu

Future Move bölge/sıra rezervasyonları, gerçek/öngörülen denge ayrımı, atomik
iptal/tamamlanma, iki/üç üyeli aynı/farklı gemi grup dağıtımı ve gecikmeli grup
tamamlanması uygulandı. GC-10 tur ve restorasyon bariyerleri ile GC-12 grup
maliyetleri, normal undo/checkpoint, sonuç, FIFO ve manifest sözleşmeleri korundu.
31 yeni test dahil 404 Core testi başarılı; Core statik analizi temiz.

Rezervasyon sırası için açık `issueSequence` seçimi gerekir; geminin yazılmış bölge
döngüsü kullanılır. İptal/hata konumları tüketilmiş kalır, diğer atamalar kaymaz.
Bu seçim ve mevcut iptal/grup maliyetleri için üretim varsayılanı eklenmedi.
Sonraki aşamaya kalanlar: Consequence denge birleşimi, gelişmiş gemiden depoya geri
taşıma, mobil göstergeler/animasyonlar, oynanabilir Cargo Balance bölümü ve üretim
toleransları. GC-13B.2 ve GC-14 başlatılmadı.

## GC-13A — Tamamlanan Core temeli

Dört bölge, yapılandırılmış otomatik dağıtım, ağırlık/tolerans değerlendirmesi,
normal yükleme ve dengeye bağlı ayrılma, atomiklik ve snapshot restorasyonu
tamamlandı. 24 yeni test dahil 373 Core testi başarılı; Core analizi temiz.
Cargo Balance kapalı mevcut Future Move/Linked Cargo/Consequence regresyonları geçti.

GC-13A sırasında ertelenen Future Move ve Linked Cargo denge birleşimleri yukarıdaki
GC-13B.1 kapsamında uygulandı. Consequence birleşimi ve denge etkin gemiden geri
taşıma şimdilik engellenir. Üretim yükleme sırası ve toleransları açık karar olarak kalır.

## GC-12 — Linked Cargo ve atomik grup transferi

GC-12 Linked Cargo ve Atomic Group Transfers uygulandı: model, erişim, tam hedef kombinasyonları, atomik transfer/flow, ortak Future Move, Consequence erişimi, history/outcome, mobil seçme/sürükleme ve geliştirme kanıtı. Üretim grup depo/geri alma/alan aktarımı ve ekonomi politikaları açık karar olarak kalır.

## GC-11 — Tamamlanan kapsam

GC-11.01–GC-11.12: alan/nokta referans modeli ve doğrulama; global gemi erişimi;
atomik tek/çift yönlü geçiş; açık doğrudan gemi veya sınırsız bekletme politikası;
ortak/ayrı LIFO depolar; çoklu engel, Future Move rezervasyon/kilit/tur uyumu;
undo/checkpoint ve tüm alanları kapsayan sonuç değerlendirmesi; minimal arena
kontrolleri, deterministik örnekler ve ilgili regresyon testleri. Üretim maliyetleri,
genel çıkarma/varış politikaları ve gecikmeli alan geçişi açık yapılandırma/ret
olarak korunur. PRO-01/02 ve GC-10 çözümleri korunur. GC-12 başlatılmadı.

## GC-10 — Tamamlanan kapsam

GC-10.01–GC-10.12: yapılandırma, değişmez bekleyen işlem/kaynak kilidi,
kapasite-ağırlık rezervasyonu, deterministik tur sonu tamamlanma, bir tur/en yakın
vade bekleme, açık politikaya bağlı iptal, güvenli undo/checkpoint sınırı,
GC-09 sonuçları, minimal arena kontrolleri ve ayrı çözülebilir geliştirme örneği.
PRO-01 ve üç PRO-02 çözüm kanıtları korunur. Üretim iptal maliyeti ve tam
Future Move rewind politikası açık. GC-11 başlatılmadı. Aşağıdaki durumlar tarihseldir.

## PRO-02 — Tamamlanan kapsam

PRO-02.01–PRO-02.11: mimari inceleme, tüm kenarlarda çoklu bloker/DAG doğrulaması,
görsel arena modeli, tek kamera alanı, güvenli drag-drop, gerçek gemi/depo akışı,
kompakt pause/HUD, üç deterministik örnek, undo/sonuç regresyonu ve sprite
entegrasyonuna uygun ayrı çizim/hit alanları tamamlandı.

12/24/36 yüklü örnekler gerçek komutlarla kazanılır. PRO-01 bölümü ve klasik
ekranı korunur. 9 yeni Core ve 46 yeni mobil test; toplam 245 Core / 144 mobil
test PASS, statik analiz temiz. Web debug derlemesi başarılı; gerçek Chrome
oynanışı veya cihaz testi yapılmadı. Üretim bölümü veya profesyonel grafik yoktur.

Aynı-vagon çoklu bloker ihtiyacı artık çözülmüştür. Vagonlar arası fiziksel
engelleme ayrı açık tasarım ihtiyacıdır. GC-10 başlatılmadı.

## GC-09 — Tamamlanan kapsam

GC-09.01–GC-09.12: başlangıç envanteri, Journey gönderim/ek hedef kontrolü,
gerçek dört-yol yasal hamle sorgusu, kesin hamlesizlik/hamle sınırı ve kurtarma,
belirsiz değerlendirme, terminal güvenliği, deterministik sonuç olayları ve
gizli veri içermeyen sonuç raporu uygulandı. Undo/checkpoint sonrası yeniden
değerlendirme ve gelecekteki yardım/bekleyen devam sinyali sınırı hazırdır.

55 yeni testle toplam 236 Core testi ve hedefli mobil bağlantı doğrulanır.
İlk oynanabilir prototip için motor, seçim, snapshot, legalMoves/outcome ve
kurtarma API'leri kullanılabilir; Flutter/Flame sahnesi veya sonuç ekranı yoktur.
Son gemi, süre, Endless bitişi ve ekonomi kararları açık; GC-10 başlatılmadı.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Tamamlanan teknik kapsam

GC-08.01–GC-08.12: merkezi UndoCommand, haklar, paylaşımlı değişmez geçmiş,
dört yolun snapshot restorasyonu, hamle/tur restorasyonu, monoton sürüm ve
tek/çoklu ayrılma engeli uygulandı. Journey için açık sonlu/yetkilendirilmiş
politika gerektiren, varsayılan kapalı checkpoint temeli ve tek kullanımlı
oturum/yapılandırma/ata doğrulamalı yetki hazırdır.

Otomatik checkpoint, nihai hak ekonomisi, süre/hamle politikası ve kalıcı ilerleme
tamamlanmış özellik değildir. Yeni mekanik/UI eklenmedi. GC-09 için query,
sayaçlar, manifest ve restorasyon olayları hazırdır; GC-09 başlatılmadı.
Aşağıdaki GC-07 kaydı tarihsel durumdur.

## Mevcut temel

UI-01–UI-17 uygulama ekranları, profil/ayarlar/yerel kayıt ve diller korunur.
Gerçek cihaz/Chrome QA, profesyonel ART, kimlik doğrulama, ses ve oyun sahnesi
tamamlanmış sayılmaz. GC-01 kimlik/değişmez domain temelini sağlamıştır;
manuel gemi yerleşimi varsayımları GC-02 Revised ile replaced durumundadır.

## GC-02 Revised — Tamamlanan temel

- Sort Puzzle/dokunarak seçim ve otomatik yük kabulü mimarisine geçiş.
- Veri odaklı boyut, kapasite birimi, boyuttan ağırlık; gemi/depo toplamları.
- Gerekçeli kabul doğrulaması, hedef seçmeyen aday değerlendirmesi, değişmez
  tek-gemi snapshot yüklemesi ve GC-06 checker bağlantısı.
- Vagon görünürlüğü/engel/kaynak bildirimi için veri temeli; çözüm algoritması yok.
- Dokuz belge, ilgili regresyonlar ve saf Dart sınırının doğrulanması.

Tam oyun motoru veya otomatik hedef seçimi bu aşamanın çıktısı değildir.

## GC-03 — Tamamlanan kapsam

Mevcut Train/Wagon genişletildi; çoklu tren sahipliği, başlangıç anchor/kat
verisi, doğrudan engel doğrulaması/sorguları, kaynak kaldırma snapshot'ı ve
bağımsız vagon akışı eklendi. Her tren tüm-vagonlar veya yapılandırılmış sıralı
politika kullanır. VG01–VG06 uygulandı; çoklu bloker ve özel gizleme davranışları
üretim politikası belirlenene kadar güvenli biçimde sınırlandırıldı.

GS01–GS03 ve DP01–DP04 onaylandı: tek uygun gemiye otomatik, çok gemide oyuncu
seçimi; uygun gemi yokken isteğe bağlı depo, uygun gemi varken depo yasağı;
LIFO üst yüküne dokunarak gönderme, otomatik depo boşaltmama; dolu depo reddi
tek başına kaybetme değil; Journey önceden belirli/Endless deterministik gemi
sırası; gemi değişimi mantıksal olarak anlık. Bunlar GC-03'te yürütülmedi.

## GC-04 — Tamamlanan kapsam

GC-04.01–GC-04.14: üç sabit nokta/global en fazla üç aktif gemi, üyelikten yaşam
döngüsü, veri odaklı doluluk hedefi, fiziksel aday/tam hedef ayrımı, tekli/çoklu
hedef sonuçları ve güncel hedefi yeniden doğrulama, yerel değişmez yük kabulü,
genişletilebilir ayrılma koşulları, FIFO/güvenli üçlü önizleme, mantıksal anlık
replacement, başlangıç hazırlarıyla ID sıralı sonlu toplu ayrılma ve boş kuyruk
uygulandı. Ayrılan manifest/undo engeli bilgisi korunur. GS01 ve DP04 yürütülür;
DP03'ün tanımlı kuyruk kısmı hazır, Endless üreticisi yoktur.

GC-06 checker sözleşmesi tam eşleştirme motoru değildir. Hedef üstü/toplam içi
yükün kabul politikası açık ve `requiresPolicy` sonucuyla korunur. Cargo Balance,
rezervasyon, global taşıma ve oynanabilir sahne bu tamamlanmanın parçası değildir.

## GC-05 — Tamamlanan kapsam

GC-05.01–GC-05.15: en küçük bütünleşik taşıma snapshot'ı, türetilmiş konumlar,
global cargo ID/boyut bütünlüğü, sorgu/seçim/onay/ret ve gerçekleşmiş komut ayrımı,
dört atomik taşıma yolu, LIFO ve kapasite, sınırlı gemiden geri alma hakları,
yasak yollar ve sonuçlar uygulandı. GC-03 kaldırma/vagon akışı ile GC-04 kabul/
ayrılma/FIFO yeniden kullanıldı. Başarısız ara adım özgün snapshot'ı korur;
ayrılmış manifest/undo engeli ve kimlik kümesi korunur.

Linked üyelik güvenilir callback ile doğrulanır; linked veya bilinmeyen üyelik
tekli komutla taşınmaz. Tam grup motoru, GC-06 matching, tur/hamle/undo ve oyun
sonucu uygulanmadı. Hedef aşımı politikası açık kalır. Mobil uygulama değiştirilmedi.

## GC-06 — Tamamlanan kapsam

GC-06.01–GC-06.10: beş eşleştirme türü, çevrimdışı yönlü anlamsal kayıtlar,
tip güvenli özellik/boyut/ağırlık karşılaştırmaları, açık/iç içe AND/OR,
gizli koşullar ve güvenli oyuncu ipucu projeksiyonları uygulandı. MatchingCatalog
veri doğrulaması ve CargoMatchingEngine mevcut hedef/kabul/atomik taşıma callback'ine
bağlanır. Eksik/geçersiz ile normal uyuşmazlık ayrıdır; kapasite/akış güvenliği korunur.

Üretim sözlüğü, UI, grafik veya tam yardım motoru eklenmedi. Hedef aşımı politikası
ve özgün mekaniklerin açıkları korunur. Gelecek renkli profesyonel 2.5D liman/
çok katlı düzen yönü [tasarım notunda](GAME_DESIGN.md) kayıtlıdır; kat sayısı kuralı değildir.

## GC-07 — Tamamlanan kapsam

GC-07.01–GC-07.12: mevcut transferi doğrudan saran GameState, doğrulanmış
GameConfiguration, GameEngine komut sınırı, query/komut ayrımı, normal başarılı
taşıma başına bir hamle/tur, sıfır tabanlı sayaçlar, hamle limiti, ready/active/
paused yaşam döngüsü ve deterministik sürüm uygulandı. Otomatik gemi/vagon akışları
mevcut atomik sonuçtan bir kez korunur; manifest/undo engeli ve sıralı olaylar sunulur.

Oyuncu query'leri güvenli gemi/hedef projeksiyonlarıdır. Aynı komut dizisi, query
sırasından bağımsız aynı konum/sıra/hak/sayaç sonucunu verir. Başarısız/seçim/onay
bekleyen komut eski snapshot'ı korur. Görsel olarak oynanabilir oyun sahnesi yoktur.

## Sonraki ayrı görevler — başlanmadı

| Görev | Kapsam |
| --- | --- |
| GC-08 | Undo motoru; GC-07 eski snapshot ve GC-04/GC-05 ayrılma engeli verilerini kullanma. |
| GC-09 | Nihai kazanma/kaybetme ve ilerleme değerlendirmesi; hamle tükenmesi tek başına sonuç değildir. |
| GC-12 | Linked Cargo atomik grup komutları ve global bütünlük. |

Daha sonra Future Move/kilit/rezervasyon, Consequence, atomik Linked Cargo,
otomatik yüklemeye uygun Cargo Balance, dönüşüm/köken, undo/kontrol noktaları,
Journey/Endless kayıtları, yardım, çözücü/üretim ve bölüm doğrulaması gelir.
Profesyonel görseller, Flame/Blender, ses, hesaplar, XP/ekonomi/sıralamalar ve
ücretli ürünler ayrı kapsamlar olarak kalır; değer/takvim belirlenmez.

PRO-02 güncellemesi: yoğun arena ve aynı-vagon çoklu doğrudan bloker uygulanmıştır;
vagonlar arası fiziksel engelleme sonraki tasarım kapsamında açık kalır. Örnek cargo/kat sayıları
üretim limiti değildir ve GC-07 yeni düşük limit eklemez.

GC-07 tamamlandığında durulur; GC-08 başlatılmadı. İlgili
[açık kararlar](DECISIONS.md) sonraki görevin kapsamıyla değerlendirilmelidir.
