# 06B — Devam kaydı

Başlangıç: `develop`, HEAD `f12bc5722e80e3f4825ba3bcc23627b745d4d4f4`.
Commit/push/reset/clean yapılmayacak. Önceki kullanıcı değişiklikleri korunacak.

## Kurtarma

- Mevcut kaynakta 06A görsel/kamera ve altı alıştırma değişiklikleri ile
  `quay_practice_test.dart` var. `rework-04d-2.md` eski kullanıcı biçim farkıdır.
- İndirilenler: `SailSolve-06A.patch`, `SailSolve-06A-Gorseller.zip`.
- Henüz 06B dönüşüm güvenliği, altı yeni test, 101 test veya tam regresyon logu
  bulunmadı; bunlar tamamlanmış kabul edilmiyor.
- Eski temel kanıt: 1289 PASS /20 mevcut skip; AGP 9.3.2/JDK17 build ortamı.

## Sıradaki işler

1. 06A reverse-check ve kaynak yedeği; ara patch.
2. Gerçek Journey 2/3/7/10/13/23 dönüşüm çıkmazı ve ortak uygunluk sorgusu.
3. Kamera/arena oranları ve fiziksel seçim doğruluğu; gerçek Flutter ölçümleri.
4. Altı alıştırma, yükleme sırası, durum/kayıt güvenliği ve küçük ekranlar.
5. Hedefli testler, gerçek PNG incelemesi; tam regresyon/analyze/format/diff.
6. Ayrı temiz kopyada patch ve testler; debug APK; İndirilenler teslimi.

## Tamamlanan 06B aşamaları

- `git apply --reverse --check SailSolve-06A.patch`: exit 0. Kaynak gerçekten
  06A'dır; bildirilen eski 06B düzeltmeleri bulunmadı. Temiz kopyada 06A tree:
  `37cc90bb717707d3b674ed8a6e2fc0c1e4ac1603`.
- Kaynak yedeği: `build/rework-06b/initial-worktree-backup.zip` (23 dosya).
  Referans ZIP'ten 77 gerçek PNG kurtarıldı; `compact-393.png` açıldı.
- Altı üretim çıkmazı gerçek sertifika komutlarından tekrarlandı; JSON replay
  dosyaları `build/rework-06b/reproductions/` altında. Neden:
  `remainingCargoUnshippable`. Bazıları dönüşümde, bazıları Future Move beklemede
  veya doğrudan son ham yükü depoya taşırken oluşuyor. Bu tek tip zamanlama hatası
  değildir; doğru sonlu çözümsüzlük kanıtı kaldırılmadı.
- `TransformationSafetyQueries`: gerçek immutable Core geçişiyle taşıma/son
  dönüşüm/bekleme öncesi açıklama. UI tap + drag yolları ortak sorguyu kullanır.
  Uyarıyı iptal etmek komut çalıştırmaz. Mevcut geçerli taşıma stratejileri ve
  açık kullanıcı onayı korunur; otomatik kurtarma veya sınırsız hak yok.
- Gerçek Core tabanlı izole alıştırma oturumları eklendi: yükleme, katman/depo,
  A/B aktarım, manuel dört bölge dengesi, birleştir/çıktı yükleme, Future Move ve
  bağlı yük. Gerçek oyuncu kaydına/ekonomisine erişim yok.
- Kamera standart 10 birim yükte telefon genişliğinin yaklaşık %13,5'iyle
  sınırlandırılır; yoğun alan için fit daha da uzaklaşabilir. Fiziksel polygon ve
  Core koordinatları değiştirilmedi. A/B düğmeleri gerçek alan yük sayılarını gösterir.
- Yeni backend/üretim sorgusu paketi: **13 PASS /0 FAIL** (`safety-query-proof.log`).
  Eski/yeni onboarding ve alıştırma hedefli paket: **44 PASS /0 FAIL**
  (`tutorial-targeted-2.log`). Tekrar koşular toplam başarıya eklenmeyecek.
- Henüz bitmedi: görsel/ölçüm matrisi, UI warning iptal snapshot testi, kalan
  alternatif kaynak sorgu testleri, final analyze/format/full test, temiz kopya ve APK.

Sonraki komut: ilgili yeni testler geliştirilip `flutter test --no-pub` hedefli
koşulacak. Ara patch için `python build/rework-06b/checkpoint.py <AŞAMA-INCOMPLETE>`.
Nihai patch **06A üzerine delta** olacaktır; eski kullanıcı `rework-04d-2.md`
biçim farkı dahil edilmez. Orijinal index/staging değiştirilmedi.

Kanıtlar `build/rework-06b/` altında tutulacak. Ara patch'ler **nihai değildir**.
Her önemli aşamada bu dosya ve kurtarma patch'i güncellenecek.

## Devam komutları

### Görsel ve etkileşim kapanışı

- 06B üretim sahneleri: 16 PASS; 06A temiz kopya karşılaştırması: 2 PASS.
  `measurements-06a.json` ve `measurements-06b.json` gerçek RenderBox ölçüleridir.
- Eski kayıt son dönüşüm uyarısı ve 320/393 ham yük uyarısı iptal snapshotları:
  3 PASS. Aynı iptal sonrası gerçek dönüşüm aktif kalır, çıktısı ve yasal hamlesi vardır.
- Altı alıştırmanın tüm gerçek eylemleri, tamamlanması ve oyuncu kaydının sabitliği:
  TR 320/393 ve TR/EN 320 metin 2x: 4 PASS. Küçük normal metin sahnesi 264 px
  yüksekliğe uyarlanır; depo yük görselinin dokunmayı engellemesi giderildi.
- Altı alternatif kaynak/Undo/sıradaki gemi/gizli tarif/geçersiz hedef Core testi:
  6 PASS. Yeni skip yok. Hata günlükleri saklanır, başarısız denemeler PASS sayılmaz.
- Final hedefli paket, tüm regresyon, hash, APK ve teslim henüz tamamlanmadı.

### Son kaynak durumu ve kalite kapısı

- İlk geniş layout/polygon/mekanik/onboarding paketi: 155 PASS.
- Nihai öğretici paketi: 129 PASS (`tutorial-final-target.log`). Aktarımın son
  yük çizimi artık B alanında kalmaz; tek gemilik başarı metni ayrıdır. Katman
  alıştırmasındaki uzun yük Core'da da iki birimdir, denge yükleri gerçek mavidir.
- Core tam regresyonu: **842 PASS /0 SKIP /0 FAIL** (`core-full.log`).
- Ana `flutter analyze --no-pub`: temiz (`analyze-final.log`); son küçük öğretici
  düzeltmeleri sonrası `mobile-analyze-complete.log` tekrar doğrulayacak.
- Core kapsam analizi `lib + transformation_safety_test.dart`: temiz. Tüm Core
  analizinde değişmemiş `deadlock_transformation_regression_test.dart:6,7`
  import sırası için iki eski INFO vardır; kaynak hash'i başlangıçla aynıdır.
- İlk tam mobile koşusu T05 testinin yeni uyarı adımını içermemesi nedeniyle
  279 PASS /1 FAIL noktasında durduruldu. Test artık uyarının gerçekliğini ve
  onayın öğreticiyi tamamlamadığını da doğrular (tek hedefli PASS). İkinci koşu
  görsel incelemede bulunan son alıştırma düzeltmeleri için 163 PASS /0 FAIL
  noktasında durduruldu. Hiçbiri tamamlanmış regresyon sayılmaz.
- Son ve tamamlanacak koşu: `mobile-regression-complete.log`.
- Temiz 06A kopyasında 06B ara patch apply-check ve apply: PASS. İlk debug APK
  Gradle build sürüyor; son alıştırma kaynağıyla incremental build gerekecek.
- `adb devices -l`: cihaz/emülatör yok. Fiziksel cihaz/FPS doğrulaması yapılmadı.
- 867 korunan dosyanın hash kontrolünde yalnızca Core export dosyası değişik:
  tek yeni sorgu export'u. Asset ve dependency farkı yok, eski Core kuralları aynı.

Repo: `C:\dev\sail-and-solve`. Flutter: `C:\dev\flutter\bin\flutter.bat`.
Widget görselleri için `PROTOTYPE_FONT_DIR=C:\dev\flutter\bin\cache\artifacts\material_fonts`.
Android oturum ortamı: `. .\build\android-build-gate\session-env.ps1`.
Önce bu kayıt ve `build/rework-06b/` en yeni log/ara patch'leri okunmalı;
bitmiş işler yeniden uygulanmamalı.
