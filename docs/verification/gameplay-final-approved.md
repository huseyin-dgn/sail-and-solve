# Sail & Solve — Gameplay final approved implementation

Branch `develop` · Çalışılan HEAD `c660299312b0af874149f238fcc2a71d3cbda2bf`.

## Referans ve uygulama

941×1672 referans kullanıcı mesajında görünür ve incelendi. Yerel ek dizininde yalnızca metin bulundu; ham referans PNG dosyası projeye kopyalanamadı. Referansın tamamı arka plan olarak kullanılmadı. Renderlar görünür referansla kompozisyon, gemi yönü, arena, depo ve kontroller açısından görsel olarak karşılaştırıldı; piksel eşleştirmesi yapılmadı.

Oynanışa özel yeni görsel katman; renkli liman, gerçek profil/seviye/para kapsülleri ve mevcut mağaza bağlantısı, mevcut duraklatma kontrolü, üç hedef kartı, yan profil gemiler, taş arena ve güvenlik şeritleri, metal konteynerler, krem depo ve kaynak vagon özetini kullanıyor. Varsayılan kamera üst görünümde; izometri/dönüş/yan iskele kontrolleri korunuyor.

**Referansa birebir eşleşme sağlandığı iddia edilmiyor.** Gerçek içerikteki yük sayısı ve geometri örnek dizilime zorlanmadı. İlk üretim Journey içeriği A/B mekaniği ve az sayıda görünür yük içerdiğinden referanstaki dolu arena kompozisyonundan farklı. Yoğun yığın örneği ayrıca render edildi.

## Kaynak değişiklikleri

- `apps/mobile/lib/presentation/prototype/dense_harbor_screen.dart`: üst bar bağlantısı, varsayılan kamera, viewport arena zemini, depo/tren/alt kontrol sıralaması.
- Yeni `prototype/gameplay_final_art.dart`: oynanışa özel profil/para/logo başlığı ve arena güvenlik çerçevesi.
- `prototype/quayside_layout.dart`: portre yerleşimi, alt kontrol görünümü; kısa ekranlarda önceki kompakt yerleşim.
- `prototype/dense_arena_canvas.dart`: fiziksel yüklerin altında sahte büyük vagon gövdeleri yerine arena zemini; gerçek yük ve koordinatlar korunuyor.
- `prototype/physical_cargo_token.dart`: tam fiziksel poligon içinde metal sprite; gizli renk, blokaj, bağlı yük ve katman bilgileri korunuyor.
- `prototype/premium_harbor_art.dart`: mevcut kaliteli yan profil gemi sprite'ı ve gerçek yük envanterine bağlı metal konteyner sprite'ları.
- `apps/mobile/pubspec.yaml`: yeni asset dizini.
- Yeni `apps/mobile/test/gameplay_final_render_test.dart`: gerçek Core durumlarıyla on render senaryosu.
- `apps/mobile/test/premium_arena_camera_test.dart`: yeni üstten başlangıçtan izometriye geçerek aynı dönüşüm/hit-test sözleşmesini doğrular.

## Assetler

Yerleşik imagegen ile üç bağımsız asset üretildi, alpha korunarak WebP'ye küçültüldü. Üretim istemleri: [generation.md](../../assets_source/gameplay_final/generation.md).

- `apps/mobile/assets/art/gameplay_final/harbor.webp`: 121374 bayt.
- `apps/mobile/assets/art/gameplay_final/locomotive.webp`: 28046 bayt.
- `apps/mobile/assets/art/gameplay_final/wagon.webp`: 10400 bayt.

**Yeni asset toplamı: 159.820 bayt.** Mevcut `quayside_hd_boat_*`, `quayside_hd_cargo_*` ve taş dokusu yeniden kullanıldı; mevcut assetler değiştirilmedi. Yeni paket/font eklenmedi. Sprite'lara ad, seviye, kapasite veya oyun sayısı gömülmedi.

## Mekanikler ve kapsam koruması

Core, ekonomi, XP/skor, içerik, kapasite, kayıt formatı ve sonuçlandırma değişmedi. Üç aktif iskele, dokunma/sürükleme, blokaj, gerçek footprint/yığınlar, depo/LIFO, Future Move, bağlı yük, dengeleme modalı, A/B aktarımı, dönüşüm, geri alma ve ipucu sözleşmeleri mevcut kontrolcülere bağlı. Gemi animasyonları ve gerçek yük envanteri korunuyor.

Yükler ikinci bir etkileşimli alana kopyalanmıyor. Alt tren şeridi gerçek aktif vagon sayısı/içeriği sayacıyla **kaynak özeti**; gerçek yüklerin hit-test alanı arenada. İpucu hakkı bulunmayan içerikte buton pasif ve hak göstergesi “—”. Karıştır mekaniği eklenmedi; üçüncü kontrol mevcut yük seçicisidir.

Onaylı sonuç ekranları, Cargo Balance modalı, duraklatma, profil/mağaza/haritalar ve premium sonuç assetleri değiştirilmedi. Başlangıç dosyaları hash ile karşılaştırıldı; `build/gameplay-final/scope-check.json` kaydı mevcut. Commit/push yapılmadı.

## Test ve analiz

- Dart format ve `git diff --check`: temiz.
- `flutter analyze`: temiz.
- Hedefli son paket: **44 başarılı** (render, fiziksel üretim, bağlı yük, dönüşüm, Cargo Balance).
- Ayrı hit-test/Future Move/Consequence koşusunda işlevsel testler geçti; o koşudaki tek hata daha sonra düzeltilen yeni depo render fixture'ıydı.
- Genel mobil regresyon **bir kez**: **917 başarılı, 1 başarısız, 20 mevcut atlama**. Başarısızlık başlangıcın izometrik olduğunu varsayan kamera testiydi. Test, yeni üst görünümden izometriye geçiş yapacak şekilde güncellendi; beklenti gevşetilmedi.
- Düzeltme sonrası kamera, on render ve gemi animasyonu paketi: **14 başarılı**.
- Genel paket ikinci kez çalıştırılmadı; son kamera düzeltmesinin tüm paket için yeniden koşulmuş sonucu yok. Bilinen açık test hatası kalmadı.

Loglar: `build/gameplay-final/{targeted-final,fix-tests,regression,final-visual,analyze}.log`.

Mevcut hedefli testler 320×568, 393×852, 430×932, 768×1024, 852×393 ve daha büyük viewportları; alan değişimi, sürükleme, kamera sonrası hit-test ve özel mekanikleri kapsadı. 375×667 için ayrı oynanış screenshot/test koşusu yapılmadı. Büyük metin ölçekleri genel mobil testlerde kontrol edildi; bütün boyut × dil × ölçek kombinasyonlarının ayrı görsel onayı yapılmadı.

## Screenshotlar

Aşağıdaki on Flutter widget renderı üretildi ve açılarak incelendi. Font decode/asset precache uygulanarak nihai görüntüler yenilendi.

- [gameplay-journey-standard.png](../../build/gameplay-final/screenshots/gameplay-journey-standard.png)
- [gameplay-journey-small-phone.png](../../build/gameplay-final/screenshots/gameplay-journey-small-phone.png)
- [gameplay-dense-stacks.png](../../build/gameplay-final/screenshots/gameplay-dense-stacks.png)
- [gameplay-endless.png](../../build/gameplay-final/screenshots/gameplay-endless.png)
- [gameplay-future-move.png](../../build/gameplay-final/screenshots/gameplay-future-move.png)
- [gameplay-consequence-a.png](../../build/gameplay-final/screenshots/gameplay-consequence-a.png)
- [gameplay-consequence-b.png](../../build/gameplay-final/screenshots/gameplay-consequence-b.png)
- [gameplay-linked-cargo.png](../../build/gameplay-final/screenshots/gameplay-linked-cargo.png)
- [gameplay-transformation.png](../../build/gameplay-final/screenshots/gameplay-transformation.png)
- [gameplay-depot-filled.png](../../build/gameplay-final/screenshots/gameplay-depot-filled.png)

## Sapmalar ve doğrulanamayanlar

- Yan profil için mevcut kaliteli, hafif üstten üç çeyrek yan gemi sprite'ı kullanıldı; referanstaki önden gemiler kullanılmadı.
- Gerçek bölüm geometrisi ve A/B/Future Move/dönüşüm kontrolleri, örnekteki sabit dağılımdan farklı alan ve boşluklar oluşturuyor. Örnek yük dizilimi veya kapasite kopyalanmadı.
- Kısa ekranlarda dokunma boyutlarını korumak için profil üst satırı, dekoratif tren ve geniş alt buton şeridi azaltılıyor; eski kompakt kontroller erişilebilir. Bu görünüm referansın birebir küçültülmüş hali değildir.
- Tren ve depo görselleri, hedef kartlarının boyutu ve üst başlık ayrıntıları referansla tam aynı değildir. Bu alanlarda birebir sanat sadakati kabulü verilmiş sayılmamalı.
- Gemi yükleri gerçek envanterden çiziliyor; gemi üzerindeki konumlar görsel yerleşimdir, yeni manuel yerleştirme mekaniği değildir.
- Canlı tarayıcı/Android/iOS cihaz görüntüsü veya 60 FPS ölçümü yapılmadı. Statik arka plan, ortak sprite'lar ve mevcut RepaintBoundary/animasyon yaşam döngüsü kullanılıyor; 60 FPS garanti edilmiyor.

## git diff --stat

```text
.../presentation/prototype/dense_arena_canvas.dart |   5 +-
 .../prototype/dense_harbor_screen.dart             | 638 ++++++++++-----------
 .../prototype/physical_cargo_token.dart            |  57 +-
 .../presentation/prototype/premium_harbor_art.dart | 234 ++------
 .../presentation/prototype/quayside_layout.dart    | 129 +++--
 apps/mobile/pubspec.yaml                           |   1 +
 apps/mobile/test/premium_arena_camera_test.dart    |   4 +-
 7 files changed, 474 insertions(+), 594 deletions(-)
```

## Takip edilmeyen dosyalar

```text
apps/mobile/assets/art/gameplay_final/harbor.webp
apps/mobile/assets/art/gameplay_final/locomotive.webp
apps/mobile/assets/art/gameplay_final/wagon.webp
apps/mobile/lib/presentation/prototype/gameplay_final_art.dart
apps/mobile/test/gameplay_final_render_test.dart
assets_source/gameplay_final/generation.md
docs/verification/gameplay-final-approved.md
```
