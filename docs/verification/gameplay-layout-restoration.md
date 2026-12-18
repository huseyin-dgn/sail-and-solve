# Approved Gameplay Layout Restoration

2026-12-18 · develop · Tamamlandı. Commit/push yapılmadı; 04D-2 başlatılmadı.

Zorunlu `SAIL_SOLVE_GAMEPLAY_REFERENCE.png`, mevcut bridge/ship assetleri ve son ekranlar gerçekten açıldı. `build/rework-04a/baseline/` içindeki başlangıç yerleşim dosyaları ile V2 raporu incelendi. Eski commit veya dosyaların tamamına dönülmedi.

## Geri getirilen kompozisyon

- Kaptan/seviye/gerçek ilerleme, logo, para/artı ve ayarlar kapsülleri korunur. Kontrol merkezi/panorama için portrede 96–128 px ayrılır; yan ekranlar görünür. Liman/bölüm başlığı lacivert-altın çerçeve ve çapa ile panoramanın altındadır. Duraklatma başlığın sağında 44×44 px kalır. Beyaz Hamle/Yük/Süre paneli yoktur.
- 04A öncesindeki dikey sol panel yapısı geri alındı: alan seçimi, A/B, ayırıcı, gerçek yön ve Aktar oku. Mavi kabartmalı yüzeyler ve aktif altın çerçeve korunur. Gerçek sorgu izin verince yeşil aktarım; aksi halde pasif görünüm/semantik kullanılır. Yatay kapsül dalı kaldırıldı. Gerçek seçim, yön, drag/drop ve komut doğrulaması korunur.
- Üç gemi bandı büyütüldü. Mevcut sprite 240×172,5 doğal oranında `contain` ile gösterilir; gemi sanatı yeniden üretilmedi. Kabul kartları, kilitler, yükler ve denge göstergeleri korunur.
- Sol panel ve arena aynı satırda bütünleşir. Çerçeve, kullanılabilir arena viewport'unu doldurur; önceki küçük yüzen platform ve geniş boş lacivert alan kaldırılır. Son taş/konteyner sanatı korunur. Dekoratif taş zemini mevcut kamera matrisiyle hizalanır; dekorun viewport'a uzaması yeni fiziksel hücre veya hit alanı oluşturmaz. Yük konumları ve fiziksel sınırları değişmez.
- 320 px genişlikte panel 60 px, 375'te 68 px, 393 ve üzerinde 76 px kullanır. Kompakt panelde dekoratif boşluklar azaltılır; A/B ve Aktar hedefleri en az 44 px kalır. Daha kısa/büyük metin durumlarında panel bağımsız kayabilir; yataya dönmez. Genel ekran ölçeklendirmesi eklenmedi. Gerçek yük hit polygonları ve mevcut tam boy Yük Seç alternatifi korunur.

Ortak depo ve alt üç kontrolün tasarımı değişmedi. Beyaz metrik paneli, tren/lokomotif/ray bandı, kamera/parmak butonları ve boş Future Move paneli geri gelmedi. Mevcut gerçek bekleme/iptal ve kritik uyarılar korunur.

## Görsel kanıt

Üç son PNG açılarak kontrol merkezi, bölüm başlığı, gemiler, dikey panel ve arena kompozisyonu referansla karşılaştırıldı. Yan yana inceleme: `build/gameplay-layout-restoration/comparison.html`.

| `build/gameplay-layout-restoration/screenshots/` | Boyut | Gerçek içerik |
| --- | --- | --- |
| `restored-standard.png` | 393×852 | İstanbul Boğazı Bölüm 1 |
| `restored-dense.png` | 393×852 | Rotterdam Bölüm 25, yoğun B alanı |
| `restored-se.png` | 375×667 | Aynı yoğun üretim alanı, iPhone SE ve SafeArea |

Panorama artık birkaç piksellik şerit değildir; yan ekranlar ve gemi kontrol merkezi okunur. Gemiler minyatür ikon bandından çıkarılmıştır. SE görüntüsünde yön ve Aktar oku panel içine sığar. Referanstaki beyaz metrik/tren bileşenleri özellikle alınmamıştır. Gerçek üretimdeki yük sayısı, örtülü katmanlar ve boşluklar referansın örnek envanterinden farklıdır; sahte yük eklenmedi. Görüntüler native widget renderıdır; gerçek cihaz/Chrome kontrolü yapılmadı.

## Hedefli doğrulama

- **39 geçti** — `consequence_mobile_test`, `premium_arena_camera_test`, `physical_content_integration_test`, `step02_information_test`; `targeted-final.log`. Gerçek A/B drag/drop ve yön, kamera refit/polygon hit-test, başlık/bilgi erişimi, responsive/large-text/SafeArea.
- **10 geçti** — güncellenen `rework_04a_test`; `responsive-final.log`. 320×568, 375×667, 393×852, 430×932 ve metin ölçeği 1/2; dikey panel, 44 px alan düğmeleri, gerçek yük erişimi, Yük Seç/depo işlemi, bekleme/iptal ve kaldırılan bileşenler.
- **3 geçti** — gerçek üretim görsel/yerleşim testleri; `render-final.log`. Dikey panelin arenanın solunda olması, kontrol merkezi/gemi bandı yüksekliği, kaldırılan kontroller ve üç render doğrulanır.
- Toplam **52 farklı hedefli test** başarılı. Eski 04A testlerinin yatay/full-width beklentileri yeni açık kullanıcı talimatına göre değiştirildi. Küçük fiziksel yükler için sahte geniş hit alanı yerine gerçek polygon ve mevcut Yük Seç akışı sınanır. İlk koşudaki sekiz eski yerleşim beklentisi hatası düzeltilmiştir; test atlaması eklenmedi.
- Mobil `flutter analyze --no-pub`: **No issues found** (`analyze.log`). Dart format: dokuz dosyada sıfır değişiklik. `git diff --check`: temiz. Genel regresyon çalıştırılmadı.

## Korunan kapsam ve dosyalar

Core kaynakları SHA-256 kontrolünde değişmedi. Son dönüşüm penceresi dosyası başlangıç kopyasıyla bayt düzeyinde aynı. 04B ağırlık/gemi bilgi mekanikleri, 04C outcome/deadlock, ekonomi, kayıt, üretim içeriği ve sonuç kaynaklarına dokunulmadı. Yeni asset/dependency eklenmedi. Kullanıcının mevcut değişiklikleri korundu.

Değişen sunum dosyaları (`apps/mobile/lib/presentation/prototype/`): `gameplay_final_art.dart`, `step01_information_depot.dart`, `quayside_layout.dart`, `consequence_widgets.dart`, `premium_harbor_art.dart`, `dense_harbor_screen.dart`, `dense_arena_canvas.dart`.

Testler: `apps/mobile/test/rework_04a_test.dart`, `apps/mobile/test/rework_04d_1_test.dart`. Rapor: bu dosya. Başlangıç kopyaları, göreve özel fark ve koruma kanıtı `build/gameplay-layout-restoration/baseline/`, `task-only.patch`, `scope.json` içindedir.

Kalan sınır: yoğun küçük telefon alanlarında yüklerin gerçek fiziksel footprintleri küçük kalabilir; mevcut Yük Seç alternatifi korunur. Başka tasarım değişikliği veya tutorial çalışması başlatılmadı.
