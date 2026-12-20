# 05A — İlk açılış tanıtımı ve Yardım merkezi

Baseline: `d52550aa64c0ef740610aa91e58b4ad2c2acda78`, dal `develop`. Başlangıç ağacı temizdi. Baseline 1222 PASS / 20 mevcut skip / 0 FAIL. Commit, push, reset veya sonraki aşamaya geçiş yapılmadı.

## Başlangıç altyapısı ve uygulama

Splash mevcut yerel okuma ve ilk çizim kapıları üzerinden hazır uygulamaya geçiyordu. Hazır uygulamanın `/` rotası misafire ana menüyü, diğer kullanıcıya mevcut Welcome ekranını açıyordu. Eski liman rehberi kaldırılmıştı; eski localization metinleri ve global `onboardingComplete` alanı hâlâ bulunuyordu. T01–T10 ise oyuncu sahibine bağlı ayrı tutorial belgesini kullanıyordu.

`IntroductionScreen` aynı Navigator içinde kullanılan tek beş sayfalı bileşendir. Yeni kurulumda Splash tamamlandıktan sonra `/` rotasında açılır. Tamamlama kaydı başarılı olduğunda aynı rota normal akışla değiştirilir; Welcome veya mevcut oyuncunun menüsü açılır. Journey/Endless bölümü zorla başlatılmaz. Splash, Welcome, ana menü, mod seçimi, harita, gameplay ve sonuç ekranlarının üretim tasarımları değiştirilmedi.

Yardım merkezine **Oyun tanıtımı / Game introduction** satırı eklendi. Aynı bileşen `replay: true` ile normal bir `MaterialPageRoute` üzerinde açılır. Atla, Başla ve ilk sayfadaki sistem geri Yardıma döner. Sonraki sayfalarda sistem geri bir önceki sayfaya gider. Bu tekrar akışı hiçbir kayıt yazmaz; ilerleme, cüzdan, ödül ve T01–T10 verileri byte karşılaştırmalı testte değişmez. Kaldırılan Limanı Keşfet rotası/özelliği geri getirilmedi.

## Beş ekran ve mevcut assetler

Talimatın Türkçe ve İngilizce başlık/açıklamaları ARB kaynaklarına aynen eklendi; mevcut Flutter l10n üretimiyle erişim sınıfları güncellendi.

| Kimlik | Başlık | Görsel kaynak / anlatım |
|---|---|---|
| ONB01 | Kaptan, hoş geldin! / Welcome aboard, Captain! | `brand.png`, `gameplay_final/ship-v2.webp`; yükleri doğru gemilere ulaştırma ve sefer tamamlama |
| ONB02 | Yükle ve yola çıkar / Load and set sail | `game_cargo_blue_long.webp`, aynı mevcut gemi ve vektörel yön oku; manuel gemi içi yerleştirme gösterilmez |
| ONB03 | Her hamleni planla / Plan every move | `game_cargo_teal_long.webp`, `game_cargo_gold_small.webp`, vektörel denge ikonu; sade katman/denge kompozisyonu |
| ONB04 | Dünyaya açıl / Explore the world | `journey_region_turkey.webp`, mevcut içerikten liman kompozisyonu ve pusula; yeni liman/ödül vaadi yok |
| ONB05 | Kendi rotanı seç / Choose your course | `menu_journey_coast.webp`, `endless_ship.webp`; iki gerçek modun tanıtımı, seçim ekranının yerine geçmez |

Derin lacivert/turkuaz zemin, altın başlık ve ana eylem, mevcut logo ve orantısı korunmuş görseller kullanılır. Dalga çizgileri `CustomPainter`, küçük ikonlar mevcut Material vektörleridir. Yeni raster, font, dependency, ağ çağrısı, video veya AI görseli yoktur.

## İlk açılış, kalıcılık ve geçiş

Ayrı veri deposu veya Core şeması oluşturulmadı. Mevcut `AppSession._update` seri kuyruğu ve `LocalAppData.extraFields` kullanılır:

```json
"introduction": {"version": 1, "completed": false}
```

Yeni tanıtım görünür olduğunda başlanmış durum asenkron kaydedilir. Başla ve Atla aynı atomik işlemle bu kaydı `completed: true`, mevcut `onboardingComplete` alanını `true` yapar. Başarılı kayıt olmadan route değiştirilmez. Kayıt hatası sayfada görünür; aynı eylem tekrar denenebilir. İşlem sürerken düğmeler kilitlenir. Eski alanlarla mevcut global tamamlanma bilgisi uyumludur.

- Yerel kayıt yoksa ilk uygun açılışta tanıtım gösterilir.
- Version 1 / completed false kaydı, yarım bırakılan tanıtımın yeniden açılışta ilk sayfadan başlamasını sağlar.
- Tamamlanan tanıtım tekrar otomatik açılmaz.
- Eski kaydı olan oyuncu/misafir, bu yeni işaret bulunmasa ve eski tamamlanma alanı false olsa bile zorlanmaz. Eski kayda otomatik tamamlanma/migrasyon yazılmaz.
- Sonradan yeni misafir profili oluşturmak aynı kurulumun tanıtımını sıfırlamaz.
- Tüm yerel veriler kullanıcı tarafından silinip uygulama yeniden başlatılırsa kayıt yoktur; yeni kurulum davranışı uygulanır.
- Sistem geri ve arka plan/yeniden başlatma tamamlanma üretmez. İlk sayfada normal platform geri davranışı korunur; sonraki sayfalarda sayfa geri alınır.
- T01–T10, legacy tutorial konuları ve bütün oyuncu oyun verileri ayrı tutulur. Tanıtımı atlamak bu öğreticileri devre dışı bırakmaz.

220 ms kısa gezinme kilidi hızlı çoklu dokunmayla sayfa atlamasını engeller. Kayıt sırasında ayrı busy koruması çift bitiş/route oluşumunu engeller. Tek geçici guard timer ve ScrollController dispose edilir. Sürekli animasyon yoktur; hareket azaltma tercihi için ek animasyon çalıştırılmaz.

## Responsive ve erişilebilirlik

LayoutBuilder, gerçek SafeArea sonrası kısıtları ve metin ölçeğini kullanır; model/çözünürlük eşitliği yoktur. İçerik tabletlerde en fazla 640 mantıksal piksel genişliktedir. Kullanılabilir yükseklik <700 veya metin ölçeği >1,4 olduğunda görsel alanı en fazla 150 px'e düşer; diğer durumda en fazla 310 px'tir. İlgili viewport payı da üst sınır oluşturur. Bütün ekran ölçeklenmez.

Başlıklar kompakt görünümde 25, normal görünümde 32; açıklamalar 16 px temel boyuttadır ve sistem metin ölçeğine uyar. İçerik normalde ortalanır; sığmadığında dikey kaydırılır. İleri/Başla, Geri ve ilerleme göstergesi sabit alt alanda; Atla üstte erişilebilir kalır. Bütün eylemler en az 44×44'tür. Sayfa değişimi önceki kaydırmayı sıfırlar. Gerektiğinde açıklamanın kaydırılabildiği ve ana düğmelerin erişilebilir kaldığı test edildi.

Matris: **320×568, 360×640, 375×667, 393×852, 430×932, 768×1024 × TR/EN × metin ölçeği 1/2**. Her kombinasyonda beş sayfa ayrı kontrol edildi: 24 senaryo, 120 sayfa görünümü. Test SafeArea'sı üst 24 / alt 16 px. İlerleme göstergesi beş adımdır ve erişilebilir etiketini mevcut l10n üzerinden verir.

## Gerçek Flutter PNG'leri

18 PNG `build/onboarding-05a/screenshots/` altında üretildi ve gerçekten açılarak hiyerarşi, okunabilirlik, boşluk ve erişim kontrol edildi. Widget renderer ve gerçek assetler kullanıldı; HTML veya temsilî AI görseli yoktur.

| Sayfa | 320×568 | 393×852 |
|---|---|---|
| ONB01 | [Görsel](../../build/onboarding-05a/screenshots/ONB01-320-tr-1x.png) | [Görsel](../../build/onboarding-05a/screenshots/ONB01-393-tr-1x.png) |
| ONB02 | [Görsel](../../build/onboarding-05a/screenshots/ONB02-320-tr-1x.png) | [Görsel](../../build/onboarding-05a/screenshots/ONB02-393-tr-1x.png) |
| ONB03 | [Görsel](../../build/onboarding-05a/screenshots/ONB03-320-tr-1x.png) | [Görsel](../../build/onboarding-05a/screenshots/ONB03-393-tr-1x.png) |
| ONB04 | [Görsel](../../build/onboarding-05a/screenshots/ONB04-320-tr-1x.png) | [Görsel](../../build/onboarding-05a/screenshots/ONB04-393-tr-1x.png) |
| ONB05 | [Görsel](../../build/onboarding-05a/screenshots/ONB05-320-tr-1x.png) | [Görsel](../../build/onboarding-05a/screenshots/ONB05-393-tr-1x.png) |

Ek kanıtlar: [360](../../build/onboarding-05a/screenshots/ONB01-360-tr-1x.png), [375](../../build/onboarding-05a/screenshots/ONB01-375-tr-1x.png), [430](../../build/onboarding-05a/screenshots/ONB01-430-tr-1x.png), [tablet](../../build/onboarding-05a/screenshots/ONB01-768-tr-1x.png), [EN](../../build/onboarding-05a/screenshots/ONB01-393-en-1x.png), [320 / ölçek 2](../../build/onboarding-05a/screenshots/ONB01-320-tr-2x.png), [Yardım erişimi](../../build/onboarding-05a/screenshots/help-game-introduction.png), [normal girişe dönüş](../../build/onboarding-05a/screenshots/normal-entry-after-introduction.png).

Normal giriş PNG'sinde mevcut düğmelerin platform varsayılan fontu widget testte Ahem'e düştüğü için, yalnızca opsiyonel capture yardımcı kodu null aileli RenderParagraph'lara mevcut SDK Roboto ailesini verir. Gerçek üretim widget ağacı, yazılar, stil boyutları ve callback'ler korunur; Welcome üretim dosyası değiştirilmedi. Bu işlem normal test koşularında kapalıdır. Bu PNG fiziksel cihaz ekran yakalaması değildir.

Gameplay için görev başında beş mevcut görüntü ayrı baseline kopyasına alındı. Son gerçek renderlarda **320/360/375/393/430 genişliklerinin tamamı piksel olarak aynı**: [karşılaştırma](../../build/onboarding-05a/gameplay-pixel-comparison.json). Kompakt panorama politikası ve T01–T10 görsel bileşenleri değiştirilmedi.

## Testler ve kalite kapısı

| Kontrol | Sonuç / günlük |
|---|---|
| Başlangıç, tanıtım, auth/ayarlar ve eski rehber regresyonları | 74 PASS, exit 0 — `targeted-final.log` |
| Tanıtım + yerel veri ve Journey kalıcılığı | 52 PASS, exit 0 — `persistence-final.log` |
| Mevcut gameplay render ve erişim kontrolü | 7 PASS, exit 0 — `gameplay-pixels.log` |
| Okunabilir normal giriş PNG yakalaması | 1 PASS, exit 0 — `entry-capture-readable.log` |
| Analyze | Sorun yok, exit 0 — `analyze-gate.log` |
| Format | Değişen 12 Dart dosyası, 0 değişiklik, exit 0 — `format-gate.log` |
| `git diff --check` | Temiz |
| Tek nihai tam native regresyon | **1252 PASS / 20 mevcut skip / 0 FAIL**, exit 0; 3 dakika 16 saniye — `full-regression.log` |

Tam koşu mevcut doğru `PROTOTYPE_FONT_DIR=C:/dev/flutter/bin/cache/artifacts/material_fonts` ortamıyla başlatıldı; font dosyaları önceden kontrol edildi. [Ortam kaydı](../../build/onboarding-05a/test-environment.txt). Yeni skip eklenmedi. Ara derleme/yazı stili ve test harness hataları günlüklerde tutulur, PASS sayılmaz.

Yeni 30 test; ilk kurulum, 5 sayfanın sırası, İleri/Geri, hızlı dokunma, Başla/Atla, arka plan, yeniden başlatma, kayıt hatası/retry, eski kayıt/misafir geçişi, Help dönüşü ve kaydırma/dokunma alanını kapsar. Eski akış testlerinin ortak başlangıç yardımcısı yeni tanıtımı gerçek Atla callback'iyle geçer; üretim kapısı atlanmaz. Splash/okuma hatası testleri normal Welcome bekledikleri yerde açıkça eski kurulum kaydıyla çalışır. Tüm veriyi silme sonrası yeniden başlatma testi yeni tanıtım beklentisini doğrular. Mevcut oyun etkileşimi beklentileri gevşetilmedi.

## Değişen dosyalar ve bütünlük

- `application/app_session.dart`: mevcut kuyruğa bağlı ilk kurulum ayrımı, sürümlü başlanmış/tamamlanmış kayıt.
- Yeni `presentation/screens/introduction_screen.dart`: tek ortak 5 sayfa, mevcut asset kompozisyonları, responsive içerik ve güvenli gezinme.
- `presentation/app.dart`: Splash sonrası yalnızca uygun `/` rotasının tanıtıma yönlenmesi.
- `presentation/screens/info_screens.dart`: mevcut Yardım merkezine tekrar erişim.
- `l10n/app_tr.arb`, `app_en.arb` ve üretilen üç Dart localization dosyası: 13 yeni anahtar.
- Yeni `test/introduction_05a_test.dart`: davranış, kalıcılık, responsive ve gerçek PNG üretimi.
- `test/app_test.dart`, `foundation_test.dart`, `player_features_test.dart`, `splash_screen_test.dart`: yeni ilk açılış beklentileri ve eski kurulum test fixtures.
- Bu rapor. `build/` artefaktları oyun asseti veya yeni dependency değildir.

Son kontrolde `docs/verification/rework-04d-2.md` üzerinde harici tablo biçimlendirme değişiklikleri görüldü. Bu dosya 05A kapsamında düzenlenmedi; mevcut değişiklikler korunup geri alınmadı.

Baseline karşılaştırmasında **75 Core kaynağı, 711 mevcut asset ve 8 workspace manifest/kilit dosyası değişmedi**. Asset/Core hash'leri ham SHA-256; manifest/kilitler baseline Git blobuyla LF normalize SHA-256 karşılaştırılır. [Bütünlük kaydı](../../build/onboarding-05a/integrity-final.json). Telefon portrait politikası, gameplay kaynakları, polygonlar, Core, ekonomi/ödüller, modlar ve eski tutorial kaynaklarında fark yoktur.

## Performans ve sınırlar

Yalnızca mevcut sayfanın görselleri çizilir. Görseller `BoxFit.contain` ve en fazla 640 px decode genişliği kullanır. Başlanmış kayıt Splash'ı uzatmadan asenkron mevcut kuyruğa gider. Sürekli animasyon/controller, sayfa ön yükleme, ağ isteği veya video yoktur. Guard timer ve ScrollController dispose edilir; route tamamlandıktan sonra öğretici dinleyicisi bırakılmaz.

Bu doğrulama native Flutter widget renderer ve test deposuyla yapılmıştır. Fiziksel cihazda süreç öldürme, ekran okuyucu, frame/bellek benchmark'ı ve Android/iOS build yapılmadı; bunlar başarılı olarak sunulmaz. Kapanma/yeniden açılma aynı kalıcı TestStore'u yeni AppSession ve uygulama instance'ına yükleyerek doğrulandı. Chrome CanvasKit ve Android JDK yeniden araştırılmadı. Yeni bir 05A teknik borç veya çözülmemiş ürün kararı tespit edilmedi; platform ve cihaz doğrulamaları bu raporun sınırıdır. Mevcut kaldırılmış rehberin kullanılmayan eski l10n anahtarları kapsam dışı temizlenmedi.

Çalışma kullanıcı incelemesine sunulur; commit/push yapılmadı, 05B'ye geçilmedi.

## 05A-2 Interactive Refinement — toplu geliştirme sonucu

Başlangıç referansı önceki yerel 05A sonucu **1252 PASS / 20 skip / 0 FAIL** idi. Yukarıdaki sonuçlar ve 18 statik PNG korunmuştur. Bu bölüm 05A-2 ve sonraki toplu çalışma talimatının güncel teslimidir.

| Aşama | Sonuç |
|---|---|
| P0 | Yerel 05A ve kullanıcı değişiklikleri korundu; reset/clean/checkout yok. Devam kaydı `build/onboarding-05a-interactive/progress.md` içinde. |
| P1 | Beş etkileşimli sahne, swipe ve sonlu geçişler tamamlandı. İlk açılış, kayıt, replay ve Yardım mimarisi yeniden yazılmadı. |
| P2 | Mevcut gerçek olay/yanlış işlem öğretici testleri geçti. Eski tamamlanmış aşamalar yeniden geliştirilmedi. T09 için üretimde olmayan Undo hakkı eklenmedi. |
| P3 | **ENGELLİ:** önceki sohbet ve depoda uygulanabilir 05B görev tanımı yok. `DEVELOPMENT_ROADMAP.md` ve `step02-software-completion.md` sonraki GC final aşamalarını ayrı kapsam/haricî platform kapıları olarak kaydediyor. Özellik, ödeme sağlayıcısı veya tasarım kararı uydurulmadı. |
| P4–P7 | Mevcut mekanik/ilerleme/kayıt testleriyle risk doğrulaması, responsive ve lifecycle kontrolü, Core/asset/dependency bütünlüğü yapıldı. Doğrulanmış yeni gameplay veya ekonomi hatası bulunmadı; bu alanlar değiştirilmedi. Bu sonuç fiziksel cihaz veya üretim servis sertifikasyonu değildir. |

### Tasarım ve etkileşim

- **ONB01:** katmanlı deniz, logo görünümü, hafif gemi salınımı ve dokunmada su izi. Açılış 1800 ms, dokunma 720 ms; sonunda gemi başlangıç konumuna döner. Ana eylem **Demir al! / Set sail!**.
- **ONB02:** iki renk yük ve renkli kabul/sayaç etiketli iki temsili gemi. Yanlış seçimde hafif 220 ms tepki; doğru seçim 560 ms otomatik yük hareketi, yerel 0/1→1/1 sayacı ve başarı işareti. Manuel gemi içi yerleştirme veya gerçek oyun komutu yok. Gemi ayrılış demosu eklenmedi; bu isteğe bağlıydı.
- **ONB03:** üst yük alttakini kısmen kapatır. Engelli dokunuş ayrı uyarı verir; üst yük 560 ms'de depoya gider, ardından alt yük açılır. Başarı, üst yük hâlâ hareket ederken gösterilmez. A/B ve denge küçük destekleyici vektör işaretleridir.
- **ONB04:** mevcut kampanya bağlarından İstanbul Boğazı, Çanakkale Boğazı ve İzmir Körfezi; mevcut `JourneyMapGeometry` ve bölge geometrisi kullanılır. 44 px'ten büyük liman işaretleri ad/görsel seçer; rota imleci gerçek coğrafi rota boyunca 400 ms ilerler. Yeni harita verisi, liman açma veya ilerleme yok.
- **ONB05:** ayrı Journey/Endless kartları, 220 ms seçim tepkisi, altın çerçeve ve kısa TR/EN açıklama. Kartlar mod başlatmaz. Son eylem **Maceraya başla! / Start your adventure!**, mevcut normal giriş akışını açar.

Yalnızca onboarding'e ait yerel state kullanılır; demo dosyasında HarborSession, GameEngine komutu, cüzdan veya kayıt erişimi yoktur. Demo yapmadan beş sayfa tamamlanabilir. Swipe/İleri/Geri aynı mevcut 220 ms gezinme kilidini kullanır. Sayfa değişimi 240 ms'dir; önceki sayfanın demo state'i ve controller'ı hemen dispose edilir.

Hareketler sonludur; sürekli ticker/partikül/blur yoktur. Sadece sahne alt ağacı AnimatedBuilder ile çizilir; tüm ekran her karede rebuild edilmez. RepaintBoundary, 640 px decode sınırı ve mevcut harita cache'i kullanılır. Arka plan ve TickerMode hareketi dondurur; hareket azaltmada etkileşim sonucu animasyonsuz okunur. Controller/observer temizliği ve geçiş sırasında iptal test edildi. FPS/RAM/termal başarı ölçülmedi.

Kompakt görseller ölçek 1'de yaklaşık 252 px, ölçek 2'de 350 px; büyük görünümde en fazla 400 px'tir. Küçük ekranda boşluk azaltıldı, başlıklar korunur; büyük metinde dikey kaydırma kullanılır. Navigasyon viewport içinde, bütün demo/düğme hedefleri en az 44×44'tür. 6 viewport × TR/EN × ölçek 1/2 kontrol edildi. Gerçek testte bulunan küçük hedef ve açıklamanın liman işaretlerini kapatması sorunları düzeltildi; test eşiği gevşetilmedi.

### Gerçek Flutter görselleri

25 PNG `build/onboarding-05a-interactive/screenshots/` altında; eski PNG'ler değiştirilmedi. Hepsi widget renderer/gerçek assetlerden üretilmiştir. Başlık, yazı, hedef ve kontrol yerleşimleri gerçekten açılıp incelendi.

| Sayfa | 320×568 | 393×852 |
|---|---|---|
| ONB01 | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB01-320-tr-1x.png) | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB01-393-tr-1x.png) |
| ONB02 | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB02-320-tr-1x.png) | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB02-393-tr-1x.png) |
| ONB03 | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB03-320-tr-1x.png) | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB03-393-tr-1x.png) |
| ONB04 | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB04-320-tr-1x.png) | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB04-393-tr-1x.png) |
| ONB05 | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB05-320-tr-1x.png) | [Görsel](../../build/onboarding-05a-interactive/screenshots/ONB05-393-tr-1x.png) |

Kontrollü animasyon kareleri: [gemi 0 ms](../../build/onboarding-05a-interactive/screenshots/ship-000.png), [240 ms](../../build/onboarding-05a-interactive/screenshots/ship-240.png), [dinlenme](../../build/onboarding-05a-interactive/screenshots/ship-rest.png); [yükleme önce](../../build/onboarding-05a-interactive/screenshots/loading-before.png), [ara kare](../../build/onboarding-05a-interactive/screenshots/loading-mid.png), [sonra](../../build/onboarding-05a-interactive/screenshots/loading-after.png); [katman önce](../../build/onboarding-05a-interactive/screenshots/layers-before.png), [sonra](../../build/onboarding-05a-interactive/screenshots/layers-after.png); [liman ara kare](../../build/onboarding-05a-interactive/screenshots/port-selected-mid.png), [seçili liman](../../build/onboarding-05a-interactive/screenshots/port-selected.png); [Journey](../../build/onboarding-05a-interactive/screenshots/mode-journey.png), [Endless](../../build/onboarding-05a-interactive/screenshots/mode-endless.png).

Ek görünümler: [EN](../../build/onboarding-05a-interactive/screenshots/ONB02-393-en-1x.png), [küçük ekran / ölçek 2](../../build/onboarding-05a-interactive/screenshots/ONB03-320-tr-2x.png), [tablet](../../build/onboarding-05a-interactive/screenshots/ONB04-768-tr-1x.png). Kareler `pumpAndSettle` ile sona atlanmadan tam test zamanında alındı. Gemi 0→240 ms karşılaştırmasında 42.050 piksel değişir; test ayrıca gemi transformunun değiştiğini doğrular. [Kare/bütünlük kaydı](../../build/onboarding-05a-interactive/verification.json). Video kaydı yapılmadı; mevcut ortamda ffmpeg komutu bulunamadı, yeni yazılım kurulmadı. Kare kanıtları fiziksel cihaz kaydı olarak sunulmaz.

### Teknik sonuç ve devam noktası

- Hedefli birleşik doğrulama: **104 PASS**, `targeted-gate.log`; son etkileşim/lifecycle koşusu **32 PASS**, `interactive-final.log`. Kayıt belgesi byte olarak aynı kalır; engelli yük, yanlış renk, sayaç, liman/kart seçimi, hızlı swipe+düğme, animasyon sırasında çıkış ve arka plan test edilir.
- Analyze: temiz (`analyze-final.log`). Format: **14 Dart dosyası, 0 değişiklik** (`format-final.log`). Diff kontrolü temiz.
- İlk kapsamlı koşu: **1282 PASS / 20 mevcut skip / 2 tamamlanamadı**, exit 1 (`full-regression.log`). Değişmeyen `harbor_render_test.dart` içindeki telefon/masaüstü render testleri `did not complete` verdi; assertion hatası veya kesin kök neden çıktısı yoktu. Aynı dosya, aynı font ortamıyla tek başına **8/8 PASS**, exit 0 (`render-closure.log`). Test ve üretim kodu bu sonuç için değiştirilmedi.
- Toplu talimattaki “mümkünse tek kapsamlı koşu” sınırına istisna olarak, açık kalan bu kapı için **bir seri kapsamlı kapanış** yapıldı: **1284 PASS / 20 mevcut skip / 0 FAIL**, exit 0, 8 dakika 37 saniye (`full-regression-serial-closure.log`, `--concurrency=1`). İlk başarısız sonuç korunur; kesin paralel render kök nedeni bulunmuş gibi gösterilmez. Tekrar koşular benzersiz başarı sayısına eklenmez: 1252 baseline + 32 yeni test = 1284.
- Core **75**, asset **711**, manifest/kilit **8** dosyada fark yok; önceki **18 onboarding PNG** ve **5 mevcut gameplay PNG** aynı. Değişmeyen gameplay için gereksiz yeni PNG üretilmedi; kaynakları değişmedi ve mevcut responsive/polygon testleri tam koşuya dahildir. Bu son madde yeni bir gameplay piksel yakalaması iddiası değildir.
- Bu aşamanın dosyaları: `introduction_screen.dart`, yeni `widgets/introduction_demo.dart`, TR/EN ARB ve üretilen l10n dosyaları, yeni `introduction_interactive_test.dart`, bu rapor. 05A'nın kayıt/Help dosyaları ve diğer kullanıcı değişiklikleri korunur. Yeni asset/font/dependency/migration yoktur.

Kalan sınırlar: tanımsız 05B; yol haritasının belgelediği harici servis/platform kapıları; paralel render koşusunun açıklanamayan tamamlanmaması; fiziksel cihaz performansı ve video kaydı. Chrome CanvasKit/JDK yeniden araştırılmadı. **Sonraki oturumun devam noktası:** bu 05A-2'yi yeniden uygulamadan mevcut kayıt ve kanıtları kullan; 05B ancak gerçek görev tanımı sağlandığında ele alınabilir. Kullanım bütçesini ölçen araç yoktur, canlı kota yüzdesi iddia edilmedi. Commit/push yapılmadı.
