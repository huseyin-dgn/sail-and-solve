# Experience Rework 04A

2026-12-17 · `develop` · Commit/push yapılmadı.

Hamle/Yük/Süre paneli, lokomotif/vagon ön izlemesi/raylar ve arena köşelerindeki kamera/parmak kontrolleri kaldırıldı. Başlık 48 px satıra alındı; sağındaki duraklatma hedefi 44×44 px. Kaptan, para, logo, ayarlar, liman/bölüm bilgisi ve alt üç butonun tasarımı korundu.

Telefonlarda A/B ve gerçek aktarım hedefleri 48 px yatay satırda; hedefler en az 44 px. Arena tam genişlik kullanır. Başlık, gemi bandı ve depo dış boşlukları azaltıldı; ortak depo 56 px. Dünya koordinatları ve hit polygonları değişmedi. Mevcut kamera her alan/viewport değişiminde tüm gerçek arena sınırlarını otomatik çerçeveler; ayrıca Yük Seç erişimi korunur. Tüm ekranı küçülten ölçeklendirme eklenmedi.

Boş Future Move paneli gizlenir; bekleyen yük veya gerçek bekleme imkânı varsa bekleme/iptal kontrolleri kalır. Hamle/süre sınırı ve kalan değerler mevcut bilgi menüsünde; son üç hamle/son 30 saniye kısa, erişilebilir bağlamsal uyarıyla gösterilir. Core istatistikleri, vagon/Future Move mekanikleri, skor/ekonomi, kayıtlar, ağırlık, tarifler, sprite'lar ve sonuç ekranı uygulaması değiştirilmedi. Yeni asset yok.

## Değişen dosyalar

`apps/mobile/lib/presentation/prototype/`:

- `dense_harbor_screen.dart`: HUD/tren/köşe kontrollerinin kaldırılması, alan dağılımı, bilgi ve kritik uyarı.
- `step01_information_depot.dart`: metrik panelinin kaldırılması, başlık ve duraklatma yerleşimi.
- `quayside_layout.dart`: telefonlarda yan A/B sütununun ve tren alanının kaldırılması, dekoratif sidebar boşluklarının azaltılması.
- `consequence_widgets.dart`: telefonlar için yatay A/B/aktarım; mevcut sorgular, drag/drop ve seçim semantiği korunur.

Yeni test: `apps/mobile/test/rework_04a_test.dart`. Kaldırılan sunuma bağlı beklentileri güncellenen mevcut testler: `step02_information_test.dart`, `dense_harbor_widget_test.dart`, `future_move_mobile_test.dart`, `premium_arena_camera_test.dart`, `journey_widget_test.dart`, `endless_physical_widget_test.dart`, `dense_arena_render_test.dart`, `ui_refinement_02_inventory_test.dart`. Mevcut kullanıcı değişiklikleri üzerine yalnızca ilgili düzenlemeler yapıldı; test atlaması eklenmedi.

## Doğrulama

- İlgili dokuz widget/responsive test dosyası: **91 başarılı** (`build/rework-04a/widget-tests-final.log`). Gerçek üretim Journey, 320×568 / 375×667 / 393×852 / 430×932, metin ölçeği 1/2, SafeArea; yüklerin hit erişimi, A/B değişimi, depo onayı, alt kontroller, duraklatma/devam. Ayrıca otomatik kamera refit, fiziksel Endless aktarımı, Future Move bekleme/iptal ve mevcut sabit arena hedefleri doğrulandı.
- Gerçek fiziksel Journey rotasının duraklatma/devam kontrolü: **1 başarılı** (`journey-physical.log`). Eski Journey HUD rotasının 10 testi mevcut üretim yapılandırması nedeniyle atlandı (`journey-hud.log`); başarı sayılmadı.
- `flutter analyze --no-pub`: **No issues found** (`analyze-final.log`).
- Dart format ve `git diff --check`: temiz (`format.log`, `diff-check.log`).
- Genel mobil regresyon ve Core paketi bu görevde çalıştırılmadı.

Yalnızca üç native Flutter ekran görüntüsü üretildi ve açılarak incelendi:

- `build/rework-04a/screenshots/journey-320x568.png`
- `build/rework-04a/screenshots/journey-375x667.png`
- `build/rework-04a/screenshots/journey-393x852.png`

Üçünde de tam genişlik arena, okunabilir A→B, depo ve alt kontroller görünür. Konteyner sprite'ları ve sonuç tasarımı değişmedi. Açık işlev hatası saptanmadı; fiziksel iPhone/Chrome doğrulaması yapılmadı. Kanıtlar `build/rework-04a/` altında. Diğer paketlerin mekaniklerine geçilmedi.
