# 04D-1 Art Correction

2026-12-18 · develop · Görsel düzeltme tamamlandı; kullanıcı onayı verilmiş sayılmıyor. Commit/push yapılmadı.

## Sanat düzeltmesi

Zorunlu referans gerçekten açıldı. Konteynerlerin olukları, dört köşe bağlantısı, ince çevre çerçevesi ve hafif ön yüzü; küçük taş döşemesi, metal platform kenarı ve sarı işaretleri incelendi. Mevcut beş farklı cargo asset örneği de açılarak değerlendirildi. Reddedilen düz plastik çizim yerine referansın nesne ayrıntılarına daha yakın olan mevcut `cargo-toy` serisi seçildi.

- Kare, yatay uzun ve dikey uzun için üç ayrı WebP geometrisi kullanılıyor. Düzenli oluklar, köşe bağlantıları ve sığ ön yüz korunuyor. Mevcut tint sistemi gerçek yük rengini uygular. Ön izleme boyut oranları gerçek bir/iki hücre ölçüsüyle tutarlı hale getirildi. Arena, depo, A/B aktarımı, dönüşüm, gemi yükleri ve bilgi/güverte ekranı aynı ortak bileşeni kullanır.
- Fiziksel clip, seçim konturu ve hit-test eski gerçek polygonu kullanır. Mystery maskesi ve gerçek mekanik rozetleri korunur; gizli rengin nötr kaldığı test edilir.
- Büyük krem plakalar kaldırıldı. Küçük gri/bej taşlar fiziksel dünya koordinatlarında, mevcut aktif alan sınırları içinde çizilir. Metal kenar ve kısa sarı güvenlik işaretleri aynı boyama sınırına bağlıdır. Taşların kenardan taşması görsel kontrolde düzeltilmiştir. Dekoratif döşeme yeni yasal hücre veya dokunma hedefi oluşturmaz.
- Dönüşüm paneli lacivert/altın liman başlığı, küçük hak rozeti ve kompakt çalışma yüzeyine taşındı. Gerçek girdi kartları doğrudan denklemin solunda seçilir; aynı seçili yük ikinci bir ön izlemede tekrarlanmaz. Sağdaki gerçek tarif çıktıları ve merkezdeki ok/mekanizma simgesi birlikte görünür. İki küçük çıktı yan yanadır. Maliyet, iptal/onay, stale guard, çift komut koruması, scroll ve sabit alt işlemler korunur.

HUD, dekoratif tren, kamera/parmak kontrolleri geri eklenmedi. Kaptan/para/logo/ayarlar, bölüm başlığı, yatay A/B ve alt kontroller korunur. Kamera matrisi, viewport, fiziksel koordinatlar ve yük yerleşimleri değiştirilmedi; yalnızca platform boyaması mevcut aktif alan sınırını kullanır.

## Asset boyutu

Yeni runtime asset veya dependency eklenmedi. Yeniden kullanılan mevcut dosyalar:

| Dosya | Bayt |
| --- | ---: |
| `apps/mobile/assets/art/gameplay_final/cargo-toy-square.webp` | 8.208 |
| `apps/mobile/assets/art/gameplay_final/cargo-toy-horizontal.webp` | 12.112 |
| `apps/mobile/assets/art/gameplay_final/cargo-toy-vertical.webp` | 12.830 |
| **Toplam kullanılan set** | **33.150** |

Paketin ek runtime asset boyutu **0 bayt**; mevcut setin seçilme nedeni referanstaki konteyner ayrıntılarını taşımasıdır. ImageGen gerekmedi. Mevcut ImageCache kullanılır; nesne başına controller veya sürekli efekt eklenmedi. APK boyutu ölçülmedi.

## Dört gerçek üretim görüntüsü ve karşılaştırma

Dört son PNG gerçekten açıldı ve referanstaki nesne/yüzey ayrıntılarıyla karşılaştırıldı. Yan yana inceleme dosyası: `build/rework-04d-1-art-fix/comparison.html`. Dosya orijinal referansı ve dört PNG'yi değiştirmeden gösterir.

| `build/rework-04d-1-art-fix/screenshots/` | Boyut | Gerçek içerik |
| --- | --- | --- |
| `dense-toys.png` | 393×852 | Rotterdam Bölüm 25, B; kare ve yatay uzun yükler, bağlı grup, üst katmanlar |
| `dense-se.png` | 375×667 | Aynı yoğun üretim alanı, iPhone SE boyutu ve SafeArea |
| `transformation.png` | 393×852 | Çanakkale Bölüm 2; gerçek bir girdiden iki çıktıya split tarifi |
| `mixed-layer.png` | 393×852 | Antwerpen Bölüm 26, B; kare ve dikey uzun yük, gerçek 4. fiziksel katman |

Tam konfigürasyon kimlikleri ve görünür yüklerin boyut/katman değerleri `scenes.json` içindedir. Rotterdam: `advanced-generated-v1/320/3/allSix/manual/holding/shared/forward/0-delay-1-layout-1-wagons-1`; Antwerpen: `advanced-generated-v1/336/3/allSix/manual/direct/shared/forward/0-layout-2-wagons-1`.

Konteyner olukları ve bağlantıları önceki kapak çiziminden belirgin biçimde ayrılır; zeminde küçük düzenli plakalar ve sınırlı sarı işaretler vardır. Dönüşümdeki yinelenen yük bölümü ve geniş beyaz boşluk kaldırılmıştır. Kare/yatay/dikey boyutlar dört gerçek görüntüde doğrulanmıştır; sahte yük veya üretim içeriği eklenmemiştir.

Kalan görsel farklar: referanstaki yükler daha büyük ve dekoratif biçimde yayılmıştır. Gerçek üretimde tam örtülü alt katmanlar saklı kalır; bunları göstermek için yükler kaydırılmadı. Yoğun SE görünümündeki gerçek küçük footprintler ve oyunun özgün boşluk oranları korunur. Referansın piksel kopyası veya kullanıcı tasarım onayı iddia edilmiyor. Görseller native widget renderıdır; gerçek cihaz/Chrome doğrulaması yapılmadı.

## Hedefli doğrulama

- **78 test geçti** — `physical_content_integration`, `physical_mystery_flow_mobile`, `transformation_mobile`, `ui_refinement_03_gameplay`, `rework_04a`, `rework_04b`; log: `targeted-final.log`. Gerçek polygon köşesi hit-test, fiziksel katman/destek/örtülme, mystery, gerçek dönüşüm ve çift komut/stale güvenliği, Cargo Balance bilgi/geri taşıma akışı, 320/375/393/430 ve büyük metin/SafeArea kapsamı.
- Son boyama sınırı ve ön izleme oranı düzeltmesinden sonra **9 test geçti** — dört üretim render/etkileşim testi ve mevcut beş fiziksel/mystery testi; log: `visual-verified.log`. Bunların beşi 78 testle ortaktır: toplam **82 farklı hedefli test** başarılıdır.
- Mobil `flutter analyze --no-pub`: **No issues found** (`analyze-final.log`). Dart format: sekiz dosyada sıfır değişiklik. `git diff --check`: temiz.
- Core kaynakları SHA-256 karşılaştırması: **0 değişiklik**. Core, ekonomi, kayıt, içerik, Cargo Balance kuralları, tarifler ve outcome kaynaklarına dokunulmadı. Genel regresyon çalıştırılmadı.

## Değişen dosyalar

`apps/mobile/lib/presentation/prototype/` altında: `quayside_cargo_art.dart`, `physical_cargo_token.dart`, `gameplay_final_art.dart`, `dense_arena_canvas.dart`, `dense_harbor_screen.dart`, `transformation_widgets.dart`.

Test desteği: `apps/mobile/test/physical_mystery_flow_mobile_test.dart` nötr gerçek sprite kontrolü; `apps/mobile/test/rework_04d_1_test.dart` mevcut yardımcıyla dört düzeltme görüntüsü ve gerçek şekil/katman seçimi. Varsayılan eski altı senaryo korunur. Rapor: bu dosya. Başlangıca göre sunum farkı `build/rework-04d-1-art-fix/task-only.patch`, kapsam `scope.json` içindedir.

Mevcut kullanıcı değişiklikleri korundu. Tutorial/04D-2 veya başka paket başlatılmadı. Görsel kabul kullanıcıya aittir.
