# Sail & Solve — Final Art Implementation

12 Aralık 2026 · `develop` · HEAD `a6bc672f3c5e286a4a83e1f8f5781b9a6d72b339`

## Sonuç ve referans sınırı

Dört hedef ekran metindeki kompozisyon ve etkileşim gereksinimlerine göre uygulandı. **Görev ekinde yalnızca metin dosyası bulunuyor; belirtilen dört onaylı referans görseli oturumda ve ekler dizininde mevcut değil. Bu nedenle birebir referans sadakati veya piksel karşılaştırması doğrulanamadı.** Yeni alternatif tasarım seçenekleri sunulmadı; mevcut işlevlerin üzerine belirtilen görsel öğeler uygulandı.

- **Journey:** Metal ton geçişli kupa, yıldız kabartması, simetrik defne ve kontrollü ışık; liman silüeti, kabartmalı başlık, gerçek liman resmi ve bölüm, gerçek yıldızlar, özet/ödül panelleri ve ikonlu butonlar.
- **Cargo Balance:** Oyun paneli, kompakt seçilebilir yük satırları, numaralı gerçek renkli konteynerler, lacivert/altın gemi gövdesi ve ahşap güverte. Dört etkileşimli bölge; atanmış alanlara turkuaz vurgu; seçili bölgeye altın kenar; ayrı gemiler ve metin/ikon destekli denge durumu. İptal lacivert, Onayla yeşil.
- **Endless ART-14:** Çapa madalyonu, gerçek profil kapsülü ve para, kümülatif istatistikler, ayrı skor alanı, iğneli rekor notu, gerçek ödül ve bekleyen toplam ödül bilgisi.
- **ART-25:** Tam sahneli denizcilik zemini, geniş başlık, gerçek kalkan biçimli seviye rozeti ve defne, önceki/yeni seviye kapsülü, gerçek makbuz kazanımları, yeşil Devam Et ve lacivert Sonra.

Küçük ekranlarda uzun bilgiler kaydırılabilir. 393×852 Cargo Balance görünümünde iki yük, güverte, denge paneli ve iki alt işlem butonu birlikte görülebiliyor. Journey'de ek başarımlar/kayıt bilgileri içeriği kaydırarak erişilebilir kalıyor.

## Kaynak değişiklikleri ve ortak bileşenler

`apps/mobile/lib/presentation/` altında:

- Yeni `widgets/harbor_approved_art.dart`: yalnızca dört hedef ekrana uygulanan `FinalArtBackdrop`, `FinalArtFrame`, `FinalArtHeading`, `FinalArtButton`, `FinalArtRewardTile`, `FinalArtEmblem`, `FinalArtDeck`, `FinalArtCargo`.
- `widgets/harbor_celebration.dart`: mevcut sonlu animasyon korunarak yeni statik ambleme bağlandı.
- `widgets/journey_result_art.dart`
- `prototype/manual_balance_picker.dart`
- `widgets/endless_result_art.dart`
- `widgets/level_notice_art.dart`

Test: `apps/mobile/test/final_ui_refinement_test.dart`; mevcut responsive ve davranış beklentileri korundu, gerçek font ailesini/disabled durumu ve Core açısından geçerli dengesiz yerleşimi doğrulayan iki regresyon eklendi. Screenshot üretiminde mevcut görsellerin decode edilmesi bekleniyor.

**Assetler:** Yeni raster asset, font dosyası, paket veya pubspec kaydı eklenmedi. Kupa, madalyon, kalkan, liman silüeti, gemi ve güverte yerel `CustomPainter` vektörleridir. Yeni görsel assetlerin disk boyutu **0 bayt**; ortak vektör/widget kaynak dosyası yaklaşık **27 KB**. Mevcut logo, liman fotoğrafları ve ödül ikonları tekrar kullanıldı. Dört geliştirme screenshotı toplam **601.240 bayt**; uygulama asset paketine dahil değiller.

## Korunan kurallar ve kapsam

Core, ekonomi, skor, kayıt formatı, gerçek sonuç verileri ve önceki navigasyon sözleşmeleri değişmedi. Seçim/yeniden atama/ön izleme/iptal hamle tüketmiyor; tam atama sonrası Core ön izlemesi ve mevcut tek onay komutu kullanılıyor. Core tarafından geçerli dengesiz yükleme onaylanabiliyor. Birden fazla hedef gemi, bağlı yük ve dört bölge korunuyor.

Settlement olmadan ödül gösterilmiyor; duplicate yeni rekor kutlaması oluşturmuyor. Core'un ilk geçerli sıfır skor kaydını rekor sayma politikası aynen kaldı. ART-25 gerçek profili/makbuzu ve mevcut acknowledgement/erteleme akışını kullanıyor; ekran açmak yeniden ödül vermiyor. Kaydet ve çık/seferi bitir/devam et ve gerçek kayıp davranışları korunuyor. Bağımsız çıkış penceresi geri getirilmedi.

Başlangıçta çalışma ağacı kirliydi. `build/ui-final-art/baseline/` hedef dosyaların başlangıç kopyalarını, `scope-check.json` kapsam karşılaştırmasını içeriyor. Bu görevde **ana oynanış, arena, kamera, gemi/konteyner çizimleri, duraklatma, profil, mağaza, görev/ödül ekranları ve Core dosyaları değiştirilmedi**. Bu alanlardaki önceki değişiklikler korundu. Kabul edilmiş ortak tema/duraklatma bileşenleri yeniden tasarlanmadı.

## Doğrulama

- Değiştirilen Dart dosyaları formatlandı.
- `flutter analyze`: temiz.
- `git diff --check`: çıkış 0.
- Hedefli paket: **42 başarılı, 1 mevcut atlama**.
- Ek geçerli dengesiz yerleşim regresyonu: **1 başarılı**.
- Önceki içerik sözleşmesi (`PHYSICAL_PRODUCTION_CANDIDATE=false`): **9 başarılı**.
- Genel mobil regresyon, bir kez: **908 başarılı, 0 başarısız, 20 mevcut atlama**.

Responsive kontroller: 320×568, 375×667, 393×852, 768×1024 ve 852×393; Türkçe/İngilizce, metin ölçeği 1/2. Dört bölge, yeniden atama, bağlı yük, iki hedef gemi, iptal/onay, hamle sayısı, kayıt hatası/tekrar deneme, duplicate sonuç, gerçek kayıp ve bildirim güvenliği test edildi. Yeni skip eklenmedi; davranış beklentileri gevşetilmedi.

Loglar: `build/ui-final-art/{analyze,targeted,unbalanced,legacy,mobile-regression,diff-check}.log`.

## Görsel doğrulama

Aşağıdaki **393×852 Flutter widget renderları oluşturuldu, açıldı ve incelendi**:

- [journey-final.png](../../build/ui-final-art/screenshots/journey-final.png)
- [cargo-balance-final.png](../../build/ui-final-art/screenshots/cargo-balance-final.png)
- [endless-final.png](../../build/ui-final-art/screenshots/endless-final.png)
- [level-up-final.png](../../build/ui-final-art/screenshots/level-up-final.png)

**Font sorunu:** Önceki buton stilleri tema font ailesini korumadan yalnızca boyut/ağırlık belirliyordu; widget test motorunda bu aile belirtmeyen metinler Ahem varsayılanına düşüyordu. Hedef ekranlara özel yeni butonlar tema font ailesini koruyor. Mevcut isteğe bağlı Roboto/MaterialIcons screenshot altyapısıyla dört görüntüde metinler okunabilir; blok glif kalmadı. Metinler görsele dönüştürülmedi ve yeni font dosyası eklenmedi.

Android/iOS gerçek cihaz veya canlı tarayıcı screenshotı alınmadı. Windows Computer Use için gereken `node_repl` çalışma aracı bu oturumun araçları arasında sunulmuyor; canlı UI otomasyonu uygulanmadı. Cihaz GPU/performance ölçümü yapılmadı; yeni statik çizimler RepaintBoundary ile ayrıldı, sonlu animasyonlar ve reduced-motion/accessible-navigation tercihleri korundu.

Referans görseller mevcut olmadığı için zorunlu görsel sapmalar ölçülemiyor. İşlevsel kontrollerde açık sorun bulunmadı. Commit/push yapılmadı.

## git diff --stat

Bu komutun çıktısı önceki görevlerden kalan takipli değişiklikleri de kapsar; bu göreve ait yeni ve daha önceden takip edilmeyen dosyalar dahil değildir.

```text
.../prototype/arena_camera_projection.dart         |  18 +-
 .../prototype/consequence_widgets.dart             |  30 +-
 .../prototype/dense_harbor_screen.dart             | 196 +++--
 .../prototype/manual_balance_picker.dart           | 692 ++++++++++++++----
 .../prototype/physical_cargo_token.dart            |   8 +-
 .../presentation/prototype/premium_harbor_art.dart |  48 +-
 .../lib/presentation/screens/endless_screens.dart  | 126 +---
 .../presentation/widgets/endless_result_art.dart   | 811 ++++++++++-----------
 .../lib/presentation/widgets/harbor_pause_art.dart |  41 +-
 .../presentation/widgets/journey_result_art.dart   | 593 ++++-----------
 .../lib/presentation/widgets/level_notice_art.dart | 353 +++++----
 .../presentation/widgets/profile_final_art.dart    |   7 +-
 .../lib/presentation/widgets/store_final_art.dart  |  12 +-
 apps/mobile/test/endless_physical_widget_test.dart |   4 +-
 apps/mobile/test/endless_widget_test.dart          |   4 +-
 15 files changed, 1583 insertions(+), 1360 deletions(-)
```

## Yeni / takip edilmeyen dosyalar

Bu görevde yeni eklenenler: `apps/mobile/lib/presentation/widgets/harbor_approved_art.dart` ve bu rapor. Diğer takip edilmeyen dosyalar önceki çalışmalardan mevcut; `harbor_celebration.dart` ve `final_ui_refinement_test.dart` bunlar arasından bu görevde de düzenlendi.

```text
apps/mobile/lib/presentation/widgets/harbor_approved_art.dart
apps/mobile/lib/presentation/widgets/harbor_celebration.dart
apps/mobile/lib/presentation/widgets/harbor_reward_art.dart
apps/mobile/test/art_final_presentation_test.dart
apps/mobile/test/endless_exit_refinement_test.dart
apps/mobile/test/final_ui_refinement_test.dart
docs/verification/ui-refinement-final.md
docs/verification/ui-final-art.md
```
