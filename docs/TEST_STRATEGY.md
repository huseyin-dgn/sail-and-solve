# Sail & Solve — Test stratejisi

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
