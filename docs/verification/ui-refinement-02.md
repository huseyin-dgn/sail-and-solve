# SAIL & SOLVE — V2 UI Refinement 02

2026-12-15 · `develop` · Commit veya push yapılmadı.

## Kapsam ve uygulama

Görev başındaki kullanıcı değişiklikleri korundu. Başlangıç dosya SHA-256 değerleri ve kopyaları `build/ui-refinement-02/baseline/` altında; kapsam karşılaştırması `build/ui-refinement-02/changed-files.json` ve `scope.json` içinde. Kontrol edilen 1,705 mevcut dosyadan yalnızca aşağıdaki altı sunum dosyası değişti; diğerleri aynı kaldı, silinen dosya yok:

| Dosya (`apps/mobile/lib/presentation/prototype/`) | Değişiklik |
| --- | --- |
| `step01_information_depot.dart` | Altın kenarlı, açılı köşeli lacivert bölüm plakası; küçük ekranda da çapa; ad/numara aralığı; yatayda kompakt plaka; ortalı bilgi kontrolü. Pause için gerçek 44×44 alan. |
| `dense_harbor_screen.dart` | Tek kenarlı açık mavi pause kontrolü; 44 px alan ve ortalı ikon; mevcut basılma geri bildirimi ve callback. Daha kompakt depo. Oturumdan türeyen tren/vagon envanteri. |
| `consequence_widgets.dart` | Büyük A/B harfleri ve grid; altın aktif çerçeve; yön, ok ve Aktar etiketini birleştiren modül; yalnızca geçerli hedefte yeşil yüzey. Büyük metinde taşmayan ok/etiket. Küçük telefonda dekoratif panel başlığı gizlenerek kontrol alanı korunur. |
| `quayside_cargo_art.dart` | Üç ayrı yeni konteyner silüeti kullanan ortak `ToyCargoSprite`; gerçek yük rengiyle tint. |
| `physical_cargo_token.dart` | Yeni sprite varyantları; daha hafif bloke/pending gölgesi; mevcut fiziksel polygon, hit-test, katman ve bilgi işaretleri korunur. |
| `dense_arena_canvas.dart` | Yalnızca bloke yük üstündeki koyu kaplamanın alpha değeri azaltıldı. |

Depo padding'i 5→3 px, ikon yüksekliği 40→32 px oldu: normal panel yaklaşık 12 px / %15 küçüldü. Başlık, gerçek kapasite, kabartmalı slotlar, geri alma ve yatay kaydırma korunur. Dolu depo 5/5 örneği gerçek komutlarla üretildi; kapasite birimleri ile nesne sayısı farklı olabilir.

Tren şeridi 76 px yüksekliğini korur. Her gerçek aktif tren kendi lokomotifiyle, her aktif vagon kendi kaynak kimliğiyle çizilir. Her yük bir miniature ile gösterilir; ilk üç yükle sınırlama kaldırıldı. Vagon 1, Vagon 2 ve gerçek nesne sayısı okunur; yatay kaydırma tüm vagonlara ulaşır. Boş vagona yük eklenmez, vagon yoksa şerit çizilmez. Ön izleme tıklanabilir/draggable değildir. Gizli yükün rengi kullanılmaz; nötr sprite ve `?` gösterilir. Flutter'ın ortak ImageCache'i aynı beş statik sprite'ı paylaşır; nesne başına özel decode veya yeni dependency yoktur.

Kaptan, para, logo, ayarlar, bridge/panorama asset'i, gemiler, kapasite kartları ve alt üç kontrolün bileşenleri değiştirilmedi. Game Core, ekonomi, kayıt, içerik, fiziksel koordinatlar, kamera/projeksiyon, erişim/transfer/LIFO kuralları, Future Move ve dönüşüm davranışları değiştirilmedi. Küçük portre ekranda başlık ile bilgi kontrolünün çakışmaması için başlık bölgesi 18 px uzar; kısa yatay ekranda eski 40 px korunur.

## Yeni assetler

Çalışan assetler `apps/mobile/assets/art/gameplay_final/` altında; tümü alpha kanallı WebP:

| Dosya | Boyut | Bayt |
| --- | --- | ---: |
| `cargo-toy-square.webp` | 192×196 | 8,208 |
| `cargo-toy-horizontal.webp` | 384×172 | 12,112 |
| `cargo-toy-vertical.webp` | 192×348 | 12,830 |
| `locomotive-toy.webp` | 358×208 | 28,280 |
| `wagon-toy.webp` | 384×75 | 9,706 |

Toplam çalışma zamanı asset boyutu 71,136 bayt. Konteynerler tek sprite döndürülerek üretilmez: kare, uzun yatay ve uzun dikey şekiller ayrı çizilmiştir. Varyant gerçek kapasite/yön bilgisinden seçilir; çizim mevcut placement sınırına uyar, geometri değiştirilmez. Mevcut asset bildirimi bu klasörü zaten kapsar; manifest değiştirilmedi.

Kaynaklar `assets_source/gameplay_final/refinement-02/` altında:

| Dosya | Boyut | Bayt |
| --- | --- | ---: |
| `cargo-toy-sheet.png` | 1536×1024 | 1,396,968 |
| `locomotive-toy.png` | 1774×887 | 1,487,487 |
| `wagon-toy.png` | 2172×724 | 916,758 |

Üç asset built-in ImageGen ile üretildi. Tam promptlar aynı klasördeki `prompts.md` dosyasındadır. Konteyner sheet'inin üst sırasındaki üç bağımsız silüet seçilip kırpıldı, küçültüldü ve WebP olarak kaydedildi. Önceki sprite'lar silinmedi veya üzerine yazılmadı.

## Test ve araç doğrulaması

`C:/dev/flutter/bin/` altındaki SDK kullanıldı; Flutter komutları `apps/mobile` dizininden çalıştırıldı. Okunabilir gerçek fontlar için `PROTOTYPE_FONT_DIR=C:/dev/flutter/bin/cache/artifacts/material_fonts` ayarlandı.

- Dart format: etkilenen altı sunum dosyası ve iki yeni test dosyası; son kontrolde değişiklik yok.
- `flutter analyze --no-pub`: **No issues found**.
- `git diff --check`: **başarılı**.
- Son hedefli test paketi: **73 test başarılı**; genel regresyon paketi çalıştırılmadı.

Test dosyaları: `step02_information_test.dart`, `consequence_mobile_test.dart`, `dense_harbor_widget_test.dart`, `premium_arena_camera_test.dart`, `physical_mystery_flow_mobile_test.dart`, `harbor_responsive_design_test.dart`, yeni `ui_refinement_02_inventory_test.dart` ve yeni `ui_refinement_02_render_test.dart`.

Kapsam: TR/EN ve 1×/2× metin ölçeğinde HUD, pause ve responsive kontroller; A/B drag/drop; depo onayı, LIFO, geri alma ve retrieval; çoklu blocker ve katmanlar; gerçek hit-test ve kamera ters projeksiyonu; mystery yük rengi. Yeni envanter testleri bütün gerçek yüklerin temsilini, komut sonrası kaybolmalarını, ikinci draggable kopya oluşturulmamasını ve Core açıklayana kadar gizli rengin nötr kalmasını doğrular.

Loglar `build/ui-refinement-02/` altında: `final-tests.log`, `analyze.log`, `format.log`, `diff-check.log`. Ara denemelerde yakalanan büyük metin taşması ve yatay arena yüksekliği sorunları giderildi; önceki başarısız deneme logları nihai sonuç değildir. Workspace kökünden yapılan ilk analyze, önceki çalışmaların `build/` içindeki baseline Dart kopyalarını da taradı; geçerli uygulama analyze sonucu yukarıdadır. İlk kök-dizin render denemesi asset kökü nedeniyle başarısız oldu; nihai renderlar mobile dizininden üretildi.

## Görsel doğrulama ve referans karşılaştırması

`assets_source/gameplay_final/SAIL_SOLVE_GAMEPLAY_REFERENCE.png` gerçekten açıldı. Üretilen kaynak sprite'lar ve aşağıdaki nihai Flutter widget screenshot'ları da açılıp incelendi. Bunlar emülatör veya fiziksel cihaz ekran görüntüsü değildir; gerçek cihaz doğrulaması yapılmadı.

Tüm yollar `build/ui-refinement-02/screenshots/` altındadır:

| Screenshot | Boyut | Senaryo |
| --- | --- | --- |
| `journey-standard.png` | 393×852 | Gerçek Journey başlangıcı, gerçek liman ve bölüm bilgisi |
| `small-phone.png` | 320×568 | Küçük telefon Journey |
| `journey-dense-stacks.png` | 393×852 | Yoğun, gerçek katmanlı yük yığınları |
| `consequence.png` | 393×852 | A/B, seçim yokken mavi-gri transfer |
| `consequence-transfer-ready.png` | 393×852 | Gerçek geçerli yük seçimiyle yeşil Aktar kontrolü |
| `consequence-small-phone.png` | 320×568 | Küçük telefon A/B ve yoğun yükler |
| `multiple-wagons.png` | 393×852 | Birden fazla aktif vagon; sonrakiler yatay kaydırılır |
| `depot-filled.png` | 393×852 | Gerçek oyun komutlarıyla 5/5 dolu depo |
| `endless.png` | 393×852 | Gerçek Endless aşaması; Future Move/dönüşüm kontrolleri korunur |

Referanstaki doygun renk, baskın oluklu tavan, kalın çerçeve, köşe bağlantıları ve sığ yan yüzeyler yeni konteynerlerde karşılık bulur. Önceki karanlık endüstriyel tek sprite yerine yeni oyuncak biçimleri kullanılır. Sarı/lacivert lokomotif, vagonların gerçek konteynerleri ve bağlantıları şeridi anlaşılır hale getirir. Pause ikonu ortalıdır; plakada açılı kenar ve altın çerçeve görünür. Geçersiz hedef yeşil gösterilmez.

Referanstan kalan farklar:

- Oyun gerçek yerleşimleri ve katmanları koruduğundan referanstaki boşluklu tek katmanlı kompozisyon yeniden oluşturulmaz. Yoğun örneklerde üst üste binme daha fazladır; gerçek üst yükler, kilit ve ağırlık işaretleri görünür kalır.
- Kare ve uzun sprite'lar gerçek footprint zarfına oturur; referanstaki dekoratif taşma/kalınlık sınırsız taklit edilmez. Bloke yükler hâlâ biraz gölgeli, fakat önceki kadar karanlık değildir.
- Her vagonda altı gerçek yük bulunabilen örneklerde tek büyük dekoratif konteyner yerine iki sıra küçük konteyner görünür. Kaynak sheet'inde lokomotif baca üstü çok sıkı kadrajlıdır; bu küçük şeritte kabul edilen kalan asset farkıdır.
- 320×568 ekranda arena önceliği için mevcut kompakt davranış tren şeridini gizler. Vagon envanteri bilgi penceresinden de erişilebilir. Uzun A/B listeleri bağımsız kaydırılır; kompakt panelin dekoratif konum/başlık bölümü gizlenir.
- Üst kontrol merkezi, gemiler ve alt butonlar bu görevde korunmuştur; referansa göre önceki farklılıkları devam eder. Yeni görseller referansın birebir piksel kopyası değildir.
