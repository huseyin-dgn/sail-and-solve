# Gameplay deadlock fix & UI Refinement 03

2026-12-17 · `develop` · Commit/push yapılmadı.

## Gerçek Bölüm 2: yeniden üretim ve teşhis

Kullanıcının tarif ettiği durum gerçek üretim Journey verisiyle yeniden üretildi:

`advanced-generated-v1/17/1/areasAndTransformation/cycle/holding/shared/forward/0`

Çanakkale Boğazı, Bölüm 2; 6/9 tamamlanan başlangıç yükü; iki ayrılmış gemi; kırmızı gemide 1/3; B alanında iki ham kırmızı/mor aktarım yükü; biri FIFO nedeniyle kilitli; ortak depo 0/4; dönüşüm hakkı 1; geri alma 0. İçerik, tarif, istasyon veya oyun snapshot'ı değiştirilmedi. Test desteği yalnızca `HarborSession` sorguları ve gerçek komutları kullanır.

Tekrar oynatılabilir 13 komutun sırası `apps/mobile/test/support/refinement_03_journey.dart` içinde:

1. Gerçek `convert` tarifini uygula, çıktıyı altın gemiye yükle.
2. `red-cover-1`, `blue-cover-2-0`, `blue-cover-2-1`, `blue-cover-1-0` yüklerini geçerli gemilerine yükle.
3. Gerçek `split` tarifini uygula, iki çıktıyı mavi gemiye yükle.
4. `cross-blue` yükünü A→B aktar, mavi gemiye yükle.
5. `red-a` ve `red-b` ham yüklerini A→B aktar.

**Bu tam durumda Core açısından sıfır hamle yoktur.** FIFO sırasında erişilebilir olan ilk aktarım yükünü ortak depoya alma geçerlidir; gerçek UI testi bu yükü seçip depo onayını vererek işlemi uygular. Bu nedenle 6/9 durumuna zorla kayıp verilmedi.

Dönüşümün gerçek engeli hak sayısı veya B istasyonunun erişimi değildir. Bölümün `merge` tarifi girdileri yalnızca `TransformationSource.activeWagon` konumundan kabul eder. İki ham yük artık `transferPoint` konumundadır. Bir hak kalması bu kaynak kısıtını kaldırmaz. Depoya alınmaları da bu tarifin girdisi olmalarını sağlamaz.

Önceki UI, uygun seçim bulamazsa `showTransformationDialog` içinden `null` döndürüyor, çağıran da sessizce bitiyordu. Ayrıca eski/uyumsuz seçim, istasyonun diğer geçerli tariflerini bütünüyle filtreleyebiliyordu. Her iki sorun giderildi: pencere açılır, Core'un gerçek engelini gösterir, bu durumda mevcut depo hamlesini açıklar. Uyumsuz başlangıç seçimi geçerli alternatifleri gizlemez.

Kazanılabilir gerçek çözüm de test edildi: ham kırmızı yükler aktarılmadan `merge` uygulanıp kırmızı çıktı A gemisine yüklenirse 9/9 ve kazanma oluşur. Yanlış aktarımdan sonra geri dönüş imkânı veya yeni tarif eklenmedi. Üretim Bölüm 2'de ham yükler için ortak depo/aktarım döngüleri hâlâ yasal olabilir; anlık yasal hamle değerlendirmesi bir çözülebilirlik ispatı değildir. Bu kurallar değiştirilmeden o duruma otomatik kayıp uydurulamaz.

## Core'da doğrulanan ayrı yanlış devam sorunu

`GameOutcomeEvaluator` zaten `GameLegalMoves` ve dönüşüm sorgusunu kullanıyor. Dönüşüm aday araması ise eşleşen ama tarife göre desteklenmeyen konumlardaki yükleri de kombinasyonlara sokuyor, bunları ancak son preflight'ta reddediyordu. Çok sayıda böyle girdi, gerçek seçenek bulunmasa bile arama bütçesini tüketip `isIncomplete=true` üretebiliyordu. Sonuç değerlendirmesi bu teknik belirsizlik nedeniyle kayıp ilan edemiyordu.

`transformation_engine.dart` içinde, mevcut preflight kurallarıyla zaten kesin olarak geçersiz olan kaynak türleri/başka istasyon çıktıları, kapalı istasyonlar, yetersiz hak ve tükenmiş hamle koşulları kombinasyon aramasından önce elenir. Yeni kurallar oluşturulmadı. Gerçek kombinasyon bütçesi tükenirse hâlâ `incomplete` döner; çözülmemiş politika veya teknik hata normal kayba çevrilmez.

Yeni regresyon, bir hak kalmış, depo dolu, gemiye/başka yere taşınabilen yük bulunmayan ve tarife uygun görünen girdilerin yalnızca desteklenmeyen gemi sahipliğinde olduğu geçerli bir domain durumunu sınar. Arama artık sahte belirsizlik üretmez; `noLegalMoves` ve `lost` oluşur. Başka bir test, aynı geçersiz adayların gerçek bir vagon tarifini gizlememesini doğrular.

`TransformationOptions.issues`, kimlik veya gizli eşleşme ayrıntısı taşımayan, gerçek sorgu/preflight nedenlerinin salt okunur kümesidir. UI; alan, kaynak konumu, hak, bloke/kilitli yük, eksik girdi, grup, kapasite, dolu çıktı alanı ve teknik ret için buna göre açıklama gösterir. Başarısız commit'in gerçek `transformationIssue` değeri de artık mesajda kullanılır.

`GameOutcomeEvaluator`'ın politika sözleşmesi gevşetilmedi. Başka alandaki hamle, gerçek Future Move bekleme/iptal, gerçek geri alma ve kurtarma, mevcut otomatik gemi/vagon akışları ve hedef tamamlanması aynı kurallarla değerlendirilir. Mekanizma bayrağı veya boş hak sayacı tek başına devam sayılmaz.

## Sonuç ve etkileşim akışı

Gerçek sıfır hamle, sıfır uygulanabilir bekleme/kurtarma ve tamamlanmamış hedefte Core `lost` üretir; mevcut Journey kayıp sunumu bu durum değişikliğinden açılır. Kazanma ödülü veya bölüm tamamlanması oluşturulmaz. Mevcut Journey/Endless controller ve settlement politikaları değiştirilmedi.

Dönüşüm modalı kapanınca `_modalOpen` artık `try/finally` ile temizlenir ve görünüm yenilenir. Böylece modal kapanışı sonuç sunumunu eski durumda bırakmaz. Oturum/version/alan değişirse seçim eskimiş sayılır; eski girdi/çıktılar okunmaz, onay devre dışı kalır. Onay aynı closure üzerinden iki kez çağrılsa da tek komut gönderilir. Hak maliyeti yalnızca başarılı Core komutuyla düşer. İptal salt okunurdur.

Aktarım FIFO erişimi, ilk yük depoya taşındıktan sonra gerçek sorguyla yenilenir. Kullanılmayan gemi hedefleri ve dönüşüm girdileri yeni oturum sürümünde yeniden sorgulanır. Kamera, fiziksel hit polygonları, katman/destek/blokaj kuralları yeniden yazılmadı.

## Görsel değişiklikler

- Dönüştür kontrolü: boş 70 px tam genişlik panelinin yerine mor/mavi kabartmalı, altın gerçek hak rozetli kompakt kontrol. Geçerli tarif yoksa okunabilir gri/mavi yüzey ve bilgi simgesi; dokunma açıklama penceresini açar. Mekanizma olmayan bölümlerde görünmez. Gerçek çıktılar varsa kendi erişilebilir şeridinde kalır.
- Dönüşüm penceresi: metalik mavi kenar, lacivert başlık, buz mavisi yüzey, altın hak rozeti, gerçek tarif seçimleri, gerçek renk/boyut/ağırlık bilgisiyle bağımsız girdi/çıktı sprite'ları; mavi iptal ve yeşil onay. İçerik kayar, işlemler erişilebilir kalır. Yeni tarif eklenmedi.
- Konteynerler: önceki sheet'in çok sığ yan yüzeyi yerine daha kalın ön yüz, oluk ve köşe bağlantılı üç bağımsız yeni silüet. Modulate tint gölgelendirmeyi korur; renklendirmeden sonra küçük nötr ışık çizgisi parlak kenarı geri verir. Ham/mor renkler daha canlıdır. Ön izlemelerde `contain` kullanılır; boyut varyantları orantısız esnetilmez. Gerçek arena footprint zarfı ve clip/hit-test otoritesi aynıdır.
- Vagonlar: lokomotif korundu; geniş lacivert platform, kalın sarı çerçeve, büyük metal çerçeveli tekerlekler ve görünür kancalar içeren yeni sprite. Şerit normal portrede 76→96 px; araç/yük ölçeği büyür. Gerçek bütün yükler, boyut farkıyla platform üstünde gösterilir. Etiket `Vagon n · gerçek sayı yük`; yatay kaydırma, kaynak kimlikleri, sıra ve yaşam döngüsü korunur. Gizli renk nötr kalır. Ön izlemeler ikinci oynanabilir nesne değildir.
- Aktarım yükleri: ayrı mavi sınır, Aktarım başlığı ve gerçek sayı; B/Hazır veya B/Sırada bilgisi, gerçek kilit ve yeni konteyner görselleri. FIFO dışı yüke dokunulduğunda açıklama verilir. Kaynak alan/yön, gerçek kapasite politikası ve drag/drop değişmedi.

Korunanlar: kaptan/para/logo/ayarlar, üst kontrol merkezi/panorama, bölüm başlığı, metrikler, pause, A/B seçim paneli, fiziksel Journey depo paneli ve alt üç kontrol; onaylı diğer ekranlar. Kabul edilen lokomotif tekrar üretilmedi. Yeni bağımlılık, ekonomi, içerik, tarif veya zorluk değişikliği yoktur. Ortak ImageCache ve mevcut RepaintBoundary yapısı kullanılır; yeni sürekli efekt, timer veya controller yoktur. FPS garantisi verilmez.

Sonuç ekranı butonlarında test yedek fontunun kutu karakterleri oluşturması, `HarborSceneAction` etiketine mevcut tema fontu/açık Roboto fallback'i verilerek düzeltildi. Buton düzeni, renkleri ve davranışı korunur; ilgili sonuç/tema/çıkış testleri tekrar çalıştırıldı.

### Genel regresyonda bulunan dar ekran işlev hatası

320×568 ve üst/alt güvenli alan boşlukları olan eski sabit arena örneklerinde yük dokunma hedefleri 44 px'in altındaydı. Mevcut testi gevşetmeden düzeltildi: yalnızca fiziksel olmayan, Cargo Balance kullanmayan kısa/dar sabit arenalarda gemi bandı 44 px, depo dış ayırımı 48 px olur; depo iç boşluğu küçülür ve geri alma 44 px kalır. Sonuç 15 mevcut sabit arena testinde doğrulandı. Fiziksel üretim Journey ve Cargo Balance gemilerinin onaylı sunumları bu istisnadan etkilenmez. Fiziksel koordinat veya kamera projeksiyonu değiştirilmedi.

## Yeni assetler

`apps/mobile/assets/art/gameplay_final/`, alpha WebP:

| Dosya | Piksel | Bayt |
| --- | --- | ---: |
| `cargo-volume-square.webp` | 224×230 | 12,270 |
| `cargo-volume-horizontal.webp` | 416×226 | 17,298 |
| `cargo-volume-vertical.webp` | 192×326 | 13,972 |
| `wagon-platform.webp` | 512×133 | 20,638 |

Toplam yeni çalışma zamanı asset'i: **64,178 bayt**. Önceki assetler korundu. Mevcut klasör bildirimi yeterli olduğundan pubspec değiştirilmedi.

`assets_source/gameplay_final/refinement-03/`:

- `cargo-volume-sheet.png`: 2172×724, 981,175 bayt.
- `wagon-platform.png`: 2172×724, 1,458,203 bayt.
- `prompts.md`: kullanılan built-in ImageGen promptları ve referans yolları. PNG alpha'sı kırpma/küçültme/WebP hazırlığında korundu.

## Otomatik doğrulama

SDK: `C:/dev/flutter/bin/`. Mobil komutları `apps/mobile`, Core komutları `packages/game_core` dizininden çalıştırıldı. Görsel/native testlerde SDK'nın Roboto ve MaterialIcons fontları `PROTOTYPE_FONT_DIR` ile yüklendi.

- Core tam regresyon: **825 başarılı** (`core-source-regression.log`). Son eklenen gerçek sıfır-hamle kanıtı dahil regresyon dosyası ayrıca **7/7 başarılı** (`deadlock-core-final.log`); üretim Core kodu bu iki doğrulama arasında değişmedi.
- Dönüşüm/sonuç için ilk hedefli Core paketi: **111 başarılı**.
- Hedefli mobil paket: **91 başarılı**; son görsel/dönüşüm paketi: **61 başarılı**.
- Son font düzeltmesinden sonra sonuç/tema, dönüşüm renderları, pause/restart, Endless çıkışı ve temel etkileşim paketi: **63 başarılı** (`result-font-final.log`). Küçük sabit arena/Cargo Balance/HUD/dönüşüm birleşik paketi: **110 başarılı** (`compact-final-check.log`).
- TR/EN, metin ölçeği 1/2 ve 320×568, 375×667, 393×852, 430×932, 768×1024, 852×393 dönüşüm matrisi: 24 kombinasyon.
- Genel mobil nihai sonucu: **999 başarılı, 0 başarısız, 20 mevcut atlama** (`mobile-regression-verified.log`).
- Flutter Analyze: **No issues found**; nihai tekrar sonucu logdadır.
- Dart format ve `git diff --check`: nihai loglara bakınız.

Yeni testler: `apps/mobile/test/ui_refinement_03_gameplay_test.dart`, `ui_refinement_03_chrome_test.dart`, `ui_refinement_03_render_test.dart`, iki `support/refinement_03_*.dart` yardımcısı ve `packages/game_core/test/deadlock_transformation_regression_test.dart`.

Mevcut dönüşüm, GameOutcome, Consequence, Future Move, Linked Cargo, depo, kamera/hit-test, fiziksel katman ve mystery gizlilik testleri korundu. Mevcut hiçbir test silinmedi, beklenti gevşetilmedi veya skip eklenmedi. Genel koşuda bulunan üç küçük ekran hatasının ilk başarısız çıktıları saklandı; Cargo Balance'ı koruyan son daraltma ayrıca doğrulandı. Ara Core kernel koşuları Windows frontend derleyicisinde `writeFrom ... errno=232` ile kesildi; aynı testler `--compiler source` ile tamamlandı. Bu, oyun durumunu kayıp kabul ettiren bir politika değişikliği değildir.

## Chrome ve cihaz durumu

Gerçek Chrome test koşusu denendi (`flutter test --platform chrome test/ui_refinement_03_chrome_test.dart`). Tarayıcı/test host'u açıldı, ancak Flutter web çalışma zamanı test başlamadan `Uncaught (in promise) ... object null` hatalarında kaldı; koşu sonlandırıldı. **Chrome oynanışı doğrulanmış sayılmadı.** Fiziksel cihaz kontrolü yapılmadı.

Aynı testin native Flutter koşusu gerçek üretim 6/9 oturumunu kurup dönüşüm açıklamasını açar, kaynak tüketmeden kapatır, hazır aktarım yüküne ve depoya dokunur, onayı verir; gerçek depo taşıması, FIFO güncellemesi ve animasyon kilidinin temizlenmesini doğrular. Widget kanıtı tarayıcı/cihaz doğrulaması yerine etiketlenmedi.

## Görsel teslim ve gerçek karşılaştırma

Referans `assets_source/gameplay_final/SAIL_SOLVE_GAMEPLAY_REFERENCE.png` ve üretilen kaynaklar gerçekten açıldı. Aşağıdaki ekran görüntüleri de açılıp oyun içindeki görünüm karşılaştırıldı. Bunlar native Flutter widget renderlarıdır.

`build/ui-refinement-03/screenshots/`:

| Dosya | Boyut | İçerik |
| --- | --- | --- |
| `journey-standard.png` | 393×852 | Gerçek üretim Journey başlangıcı |
| `journey-dense-stacks.png` | 393×852 | Gerçek üretim yoğun bölüm; örtülü katmanlar saklı kalır |
| `toy-containers.png` | 393×852 | Mevcut yoğun geliştirme örneğinde yeni renk/boyut/katman görselleri |
| `multiple-wagons.png` | 393×852 | Gerçek üretim aktif vagonları ve envanteri |
| `transformation-valid.png` | 393×852 | Gerçek Bölüm 2'de bir girdiden iki bağımsız çıktı veren split |
| `transformation-unavailable.png` | 393×852 | Kullanıcının gerçek 6/9 durumu, engel ve kalan depo hamlesi |
| `consequence-transfer-cargo.png` | 393×852 | Aynı gerçek durumda iki mor aktarım yükü ve FIFO ayrımı |
| `journey-no-legal-moves.png` | 393×852 | Geçerli domain kurallarıyla kurulmuş izole sıfır-hamle regresyonu |
| `journey-loss-result.png` | 393×852 | Aynı regresyonun otomatik mevcut Journey kayıp sunumu |
| `endless.png` | 393×852 | Gerçek Endless yapılandırması; mevcut mekanikler korunur |
| `small-phone.png` | 320×568 | Gerçek Journey, kompakt envanter erişimi korunur |

**İki kayıp görüntüsü kullanıcının Bölüm 2 durumuna ait değildir.** Başlangıçta dolu depo, eşleşmeyen gerçek yükler ve uygulanamayan tarif içeren yasal, bağımsız test konfigürasyonudur. Üretim Bölüm 2 verisi bu görüntüler için değiştirilmedi. Gerçek 6/9 durumunda mevcut depo hamlesi nedeniyle kayıp sonucu verilmedi.

Konteynerlerin daha kalın ön yüzleri, kabartmalı olukları, beyaz ışık kenarları ve yeni vagon tekerlek/platform hacmi oyun içinde görünür. Pencere önceki krem AlertDialog'dan ayrışır; gerçek girdi/iki çıktı ve maliyet anlaşılırdır. Aktarım alanı krem depodan görsel olarak ayrıdır.

Kalan görsel/sistem farkları: üretim yoğun bölümlerinde örtülen gerçek katmanlar referanstaki gibi yan yana açılmaz; envanterde her yükün gösterilmesi, referanstaki vagon başına tek büyük dekoratif yükten farklıdır. Kısa telefonlarda tren şeridi mevcut kompakt davranışla gizlenir. Normal portrede vagon bandı 20 px büyür; dönüşüm panelinin küçülmesi bu alanı dönüşümlü bölümlerde karşılar. Eski fiziksel zarf/perspektif korunur; referansın piksel kopyası hedeflenmedi. Chrome ve gerçek cihaz görünümü doğrulanmadı.

## Dosyalar ve kapsam kanıtı

Görev başlangıcındaki 1,717 mevcut dosyanın SHA-256 kontrolü: yalnızca şu yedi dosya değişti; diğer mevcut dosyalar aynı kaldı, kullanıcı dosyası silinmedi:

- `packages/game_core/lib/src/rules/transformation_engine.dart`
- `apps/mobile/lib/presentation/prototype/transformation_widgets.dart`
- `apps/mobile/lib/presentation/prototype/dense_harbor_screen.dart`
- `apps/mobile/lib/presentation/prototype/consequence_widgets.dart`
- `apps/mobile/lib/presentation/prototype/quayside_cargo_art.dart`
- `apps/mobile/lib/presentation/prototype/physical_cargo_token.dart`
- `apps/mobile/lib/presentation/prototype/harbor_scene_style.dart` (yalnızca etiket font fallback'i ve Dart format)

Yeni takip edilmeyen görev dosyaları: yukarıdaki dört WebP, iki kaynak PNG ve prompt dosyası; üç yeni mobil test, iki test yardımcısı, yeni Core regresyon testi ve bu rapor. Önceki görevlerden kalan takip edilmeyen dosyalar korundu.

Kanıtlar `build/ui-refinement-03/` altında: `scope.json` (tam değişen/yeni dosya listesi), `task-only.patch` (görev başlangıcına göre fark), `assets.json`, `git-status.txt`, `git-diff-stat.txt`, test/analyze/format/diff logları. `git diff --stat` başlangıçta zaten mevcut kullanıcı değişikliklerini de içerir; yalnızca bu görevin farkı değildir.

```text
 .../prototype/arena_camera_projection.dart         |   2 +-
 .../prototype/consequence_widgets.dart             | 459 ++++++++---
 .../presentation/prototype/dense_arena_canvas.dart |  21 +-
 .../prototype/dense_harbor_screen.dart             | 879 ++++++++++++---------
 .../presentation/prototype/harbor_scene_style.dart | 283 +++++--
 .../prototype/physical_cargo_token.dart            |  61 +-
 .../presentation/prototype/premium_harbor_art.dart | 228 +-----
 .../presentation/prototype/quayside_cargo_art.dart |  77 +-
 .../presentation/prototype/quayside_layout.dart    | 208 +++--
 .../prototype/transformation_widgets.dart          | 775 ++++++++++++------
 apps/mobile/pubspec.yaml                           |   1 +
 apps/mobile/test/consequence_mobile_test.dart      |   5 +
 apps/mobile/test/journey_widget_test.dart          |  14 +-
 apps/mobile/test/premium_arena_camera_test.dart    |   4 +-
 .../lib/src/rules/transformation_engine.dart       |  64 +-
 15 files changed, 1960 insertions(+), 1121 deletions(-)
```
