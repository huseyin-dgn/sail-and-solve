# Sail & Solve — 06B teknik teslim

Durum: kalite kapısı sürüyor; bu kopya henüz nihai değildir.

## Başlangıç ve kapsam

Dal `develop`, başlangıç commit'i `f12bc5722e80e3f4825ba3bcc23627b745d4d4f4`.
Kaynak, İndirilenler'deki 06A patch'inin reverse-check'iyle doğrulandı. Bildirilen
önceki 06B kaynak/test kanıtları bulunmadı; varmış gibi kabul edilmedi. 06A'nın
21 dosyalık çalışması korundu. İlk 23 dosya yedeği
`build/rework-06b/initial-worktree-backup.zip` içinde. Eski kullanıcı
`docs/verification/rework-04d-2.md` biçim değişikliği korundu ve teslim patch'ine
alınmadı. Ana index değiştirilmedi; commit/push/reset/clean yapılmadı.

Nihai patch **06A üzerine delta** olarak hazırlanır. Gerekli başlangıç 06A tree'si
`37cc90bb717707d3b674ed8a6e2fc0c1e4ac1603`.

## Oynanış ve gerçek ölçümler

Kamera telefonlarda standart 10 birim yük için ekran genişliğinin yaklaşık
%13,5'iyle üstten sınırlanır. Yoğun alan gerektiğinde daha fazla uzaklaşır;
uzun/kısa yük oranları, hit polygonları, katman ve Core koordinatları korunur.
06A'nın grup halinde sıkıştırılan görsel saha yerleşimi korunmuştur. Yeni asset,
font veya dependency eklenmedi. Menü/sonuç ekranları değiştirilmedi.

Standart telefon üst kontrol merkezi 128→112 px, gemi bandı 126→112 px ve alt
buton bandı 58→52 px oldu. Küçük telefon/tablet/yatay dalları ayrı kalır; ekranın
tamamına genel scale uygulanmaz. Sol dikey A/B paneli canlı kaynak/aktarım
sayılarını gösterir; gemiye yüklenen ve ortak depodaki yükler çift sayılmaz.

Aşağıdaki ölçüler **393×852, DPR=1, üst SafeArea 24 / alt 16** için gerçek Flutter
RenderBox ölçüleridir. Önce/sonra canonical oyun snapshot'ları tamamen aynıdır.
`arena` çerçeveli sahadır; kargo ölçüsü çizim widget'ının dış sınırıdır.

| Ölçü | Bölüm 1: 06A → 06B | Bölüm 25: 06A → 06B |
|---|---|---|
| Arena genişliği | 317 → 317 px | 317 → 317 px |
| Arena yüksekliği | 385 → 421 px | 329 → 365 px |
| Arena kazancı | +36 px / +%9,35 alan | +36 px / +%10,94 alan |
| Standart yük G×Y | 106,07×99,71 → 53,06×49,87 px | 65,13×61,22 → 53,06×49,87 px |
| Ekranda arena oranı | %36,45 → %39,86 | %31,15 → %34,56 |
| SafeArea hariç üst arayüz | 313 → 283 px | 313 → 283 px |
| SafeArea hariç alt arayüz | 114 → 108 px | 170 → 164 px |

Üst arayüz kaptan şeridi, kontrol merkezi ve gemileri; alt arayüz ise dönüşüm
istasyonu varsa onu, ortak depoyu ve alt kontrolleri içerir. Kullanıcının önceki
yaklaşık 103 px ölçüsüne karşı burada aynı dış widget sınırında 106,07 px
ölçülmüştür; farklı sınırları eşitmiş gibi karşılaştırmadık.

Gerçek PNG matrisi: 320×568, 360×640, 375×667, 390×844, 393×852, 430×932;
üretim Journey 1/2/3/7/10/13/23/25, yoğun/katmanlı/bağlı yükler ve TR/EN 2x.
Tablet ve yatay davranış hedefli testlerde ayrıca korunur. 320/375 kompakt dalı,
06A'da olduğu gibi üst profil/başlık ve liman bandını tutar; ayrı köprü panoraması
bu dalda çizilmez. Bu mevcut fallback için yeni bir panorama tasarımı üretilmedi.

| Gerçek sahne | Kontrol merkezi | Gemi bandı | Arena G×Y |
|---|---|---|---|
| 320×568 / Bölüm 1 / TR 1x | 48 px | 88 px | 264×239 px |
| 360×640 / Bölüm 25 / TR 1x | 48 px | 100 px | 296×235 px |
| 375×667 / Bölüm 3 / TR 1x | 48 px | 100 px | 311×262 px |
| 390×844 / Bölüm 7 / TR 1x | 112 px | 112 px | 314×357 px |
| 393×852 / Bölüm 25 / TR 1x | 112 px | 112 px | 317×365 px |
| 430×932 / Bölüm 25 / TR 1x | 112 px | 112 px | 354×445 px |
| 320×568 / Bölüm 25 / TR ve EN 2x | 70 px | 88 px | 264×158 px |
| 375×667 / Bölüm 2 / EN 2x | 70 px | 100 px | 311×237 px |

## Öğretici ve alıştırmalar

Beş sayfalı ilk giriş ve Yardım Merkezi erişimi korunur. Altı alıştırmada ad ve
ikon birlikte, yatay kaydırılabilir 44 px hedeflerde gösterilir. Küçük telefonda
normal metin sahnesi 264 px; metin 2x'te 380 px ve güvenli sayfa kaydırması
kullanılır. Büyük metinde açıklamalarla tüm sahnenin aynı anda görünmesi şart
koşulmaz; gerekli kontroller kapatılmaz. Dekoratif depo yükü dokunmayı yakalamaz.

`QuayPracticeGame`, üretimle aynı immutable GameEngine/GameQueries komutlarını
çalıştırır; AppSession, cüzdan veya kayıt erişimi yoktur. Örnek yapılandırmalar
yalnızca alıştırmaya aittir, üretim bölümüne yeni hak veya gemi eklenmemiştir.

- Yükleme: gerçek yanlış renk reddi; ilk elmaslı mavi gemi ayrılınca sarı yıldızlı
  sıradaki gemi gelir. Sayaç animasyon varışında gerçek sonucu gösterir.
- Katman/depo: engelli alt yük reddedilir; üst sarı depoya gider, iki birim uzun
  mavi yük gemiye yüklenir; gelen sarı gemiye depodan gerçek LIFO yükleme yapılır.
- Aktarım: gerçek A→B holding noktası, B'den gemiye yükleme; son durumda yük B'de
  hayalet çizim olarak kalmaz.
- Denge: ön solda gerçek bir kurulum yükü; kalan üç bölgenin ağırlıkları ve gemi
  ayrılması Core'dan gelir. Yeni hamle sayacı veya uydurma denge hesabı yoktur.
- Dönüşüm: iki gerçek mor girdi seçilir, hak tüketilerek uzun kırmızı çıktı oluşur;
  çıktı gerçek gemiye gönderilir. Eksik seçim tamamlanmış sayılmaz.
- Future Move ve bağlı yük: gerçek rezervasyon/bekleme ile atomik grup komutları;
  ayrı ayrı bağlı yükleme geçersizdir.

Tek gemilik aktarım/dönüşüm için ayrı TR/EN başarı metni eklendi. T01–T10 kalıcı
kayıtları ve eski oyuncuyu tekrar girişe zorlamama davranışı korunur. T05 testine
yeni güvenlik uyarısı adımı eklendi; uyarı veya ona onay öğreticiyi tamamlamaz,
yalnızca gerçek depo komutu tamamlar.

## Dönüşüm sonrası yenilginin doğrulanmış nedeni

Altı üretim bölümünde gerçek sertifika komutları yeniden oynatıldı. Normal yol
**kazanır**. Aynı yolda tarifin yalnızca aktif vagondan alabildiği ham mavi yük
geri dönüşü olmayan depoya taşındığında normal sonuç **kaybetmektir**. Aktif ve
sıradaki gemiler bu ham rengi reddeder; geride tarifte kullanılabilir eşdeğer
girdi kalmaz. Bu durum genel bir yanlış legal-move sayacı veya animasyon yarışı
değildir. Başka yasal komutlar bulunması o ham yükün kurtarılabildiği anlamına gelmez.

| Journey | Yenilginin görünür olduğu işlem | Neden / kalan yasal komut |
|---|---|---|
| 2 | Son dönüşüm | remainingCargoUnshippable / 3 |
| 3 | Son Future Move beklemesi | remainingCargoUnshippable / 1 |
| 7 | Son dönüşüm | remainingCargoUnshippable / 5 |
| 10 | Ham yükü depoya taşıma | remainingCargoUnshippable / 0 |
| 13 | Son Future Move beklemesi | remainingCargoUnshippable / 2 |
| 23 | Son Future Move beklemesi | remainingCargoUnshippable / 2 |

Replay JSON'ları konfigürasyon, başlangıç fingerprint'i, yük ID'si ve gerçek
komutları içerir. `rework_06b_mechanics_test.dart` bunları üretim sertifikasından
yeniden üretir; testler harici/ignored JSON dosyasına bağımlı değildir.

Yeni `TransformationSafetyQueries`, geçerli immutable Core geçişini simüle eder;
ikinci bir hamle validator'ı değildir. Tap ve drag taşıma yolları, dönüşüm ve son
Future Move beklemesi aynı sorguyu kullanır. Depoya/aktarıma taşınacak ham girdi
tarifte kullanılamıyor, gemiler reddediyor ve Undo ile kurtarılamıyorsa önceden
açıklanır. Eski kayıt zaten bu durumdaysa yenilgiye götüren işlem ayrıca uyarılır.
Desteklenen depo tarifi, uygun sıradaki gemi, gizli tarif bilgisi, geçersiz komut
ve gerçek Undo durumu için yanlış uyarı testleri vardır.

Uyarı stratejiyi yasaklamaz: oyuncu açıkça “Yine de uygula” diyebilir. Gerçek
çıkmaz yenilgisi kaldırılmaz, otomatik kurtarma, sınırsız hak veya sahte gemi yoktur.
Bu sorgu her stratejinin kazanılabilirliğini ispatlayan sınırsız bir solver değildir.
Geri dönmek komut çalıştırmaz: cargo/stack/ship/storage/wagon, haklar, hamle,
history/pending, oyun durumu ve oyuncu kaydı canonical snapshot ile aynıdır.
İptalden sonra gerçek dönüşüm yapılabildiği, çıktısının ve yasal hamlesinin kaldığı
320 ve 393 px widget testlerinde doğrulanmıştır.

## Doğrulama ve teslim

Mobil tam regresyon sürüyor; sonuç tamamlandığında buraya eklenecek.

| Kontrol | Gerçek sonuç / kanıt |
|---|---|
| Layout/polygon/mekanik hedefli | 155 PASS /0 FAIL, `layout-targeted.log` |
| Son öğretici/T01–T10 hedefli | 129 PASS /0 FAIL, `tutorial-final-target.log` |
| Ham yük/legacy uyarı ve görsel matrisi | 20 PASS /0 FAIL, `final-captures-2.log` |
| Tam Core regresyonu | 842 PASS /0 SKIP /0 FAIL, `core-full.log` |
| Mobil analyze | No issues found, `mobile-analyze-complete.log` |
| Core yeni kapsam analyze | No issues found, `core-scope-analyze.log` |
| Değişen Dart dosyaları format | 32 dosya /0 değişiklik, `format-final.log` |
| Temiz kopya hedefli test | 37 PASS /0 FAIL, `proof-targeted.log` |
| Temiz kopya analyze | No issues found, `proof-analyze.log` |

Tekrar koşular toplam başarı sayısına eklenmez. İlk mobile koşu eski T05 testinin
yeni uyarı adımını içermemesi nedeniyle 279 PASS /1 FAIL iken, ikinci koşu son
alıştırma görsel düzeltmeleri için 163 PASS /0 FAIL iken durduruldu. Bunlar tam
regresyon olarak sunulmaz. Son tam koşunun günlüğü `mobile-regression-complete.log`.

Tüm Core analizinde başlangıçla aynı hash'e sahip
`test/deadlock_transformation_regression_test.dart:6,7` için iki eski import sırası
INFO'su vardır (`core-analyze-final.log`). Yeni Core kapsamı temizdir; bu ilgisiz
dosya değiştirilmedi. Mobil analyze bunlardan bağımsız olarak temizdir.

### Temiz kopya, bütünlük ve APK

İlk güvenli kopya `build/rework-06b/clean-06a`; ikinci bağımsız uygulama kopyası
`build/rework-06b/final-apply-proof`. İkisinde başlangıç commit'i f12bc57 ve 06A
aynıdır. İkinci kopyada 06A tree'si ayrıca `git write-tree` ile 37cc90b doğrulandı;
06B kaynak patch'i `git apply --check` ve gerçek `git apply` ile uygulandı,
offline bağımlılıklar hazırlandı, analyze ve 37 hedefli test çalıştı.

APK ilk kopyada son öğretici kaynağıyla tekrar derlendi:
`flutter build apk --debug --no-pub`, **exit 0**, Gradle 146,7 saniye.
İlk boş build cache koşusu 715,9 saniyeydi; eski ara kaynak APK'sı teslim edilmedi.
Yalnızca mevcut JDK17 oturum bootstrap'i kullanıldı; sistem/Flutter/Gradle/AGP/
Kotlin sürümleri değiştirilmedi.

Teslim APK: `C:\Users\hdgn5\Downloads\SailSolve-06B-debug.apk`.
Kaynak build çıktısı:
`build/rework-06b/clean-06a/apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
Boyut **206.121.645 bayt** (yaklaşık 196,57 MiB).
SHA-256:
`e3d40dca5f7b5863b27037e060a059bac833a2922d21595d47db7fce9f523258`.
`apksigner verify --verbose`: doğrulandı, tek signer, v2 imza. Bu **debug** APK'dır;
store release imzası veya yayın artefaktı olarak sunulmaz.
`aapt`: `com.example.mobile`, 0.1.0 (1), minSDK24, targetSDK36;
ARM64/ARMv7/x86_64. Mevcut uygulama kimliği/yayın hazırlığı bu 06B görevinin
kapsamında değiştirilmedi. Bağlı cihaz olmadığı için açılış/döndürme testi yapılmadı.

MainActivity ve Android portrait politikası kaynak olarak korunmuştur. Ana
çalışma ağacındaki 867 korunan dosyanın başlangıç SHA karşılaştırmasında yalnızca
`packages/game_core/lib/game_core.dart` tek satırlık yeni sorgu export'u farklıdır.
Eski Core motor/outcome/solver kuralları, assetler ve dependency dosyaları aynı.
İki temiz kopyada kaynak/test/asset/Android ve bağımlılık kapsamındaki 1207 dosya
ana kaynakla karşılaştırıldı: **0 içerik farkı**. Git checkout nedeniyle 158/162
metin dosyasındaki CRLF/LF farkı ayrıca kaydedildi; binary assetler byte düzeyinde
karşılaştırıldı. Yeni Core sorgusu ve testi açıkça patch kapsamındadır; “Core
hash farkı sıfır” gibi yanlış bir iddia yoktur.

### Dosyalar ve güvenli uygulama

İndirilenler teslimi: `SailSolve-06B-Final.patch`, `SailSolve-06B-Gorseller.zip`,
`SailSolve-06B-Rapor.md`, `SailSolve-06B-debug.apk`, `SailSolve-06B-Uygula.ps1`.
Ara patch dosyaları `INCOMPLETE` adını taşır ve nihai teslim değildir.

Görsel paketinde 87 gerçek güncel Flutter PNG, iki eş durum 06A referansı ve iki
etiketli yan yana karşılaştırma bulunur. Ölçüm JSON'ları, altı üretim replay'i ve
kalite kapısı günlükleri ayrıca eklenir. Görseller açılarak standart/küçük ekran,
katman/bağ, dönüşüm çıktısı ve uyarı, altı alıştırma ve sonraki doğru gemi incelendi.
Karşılaştırma görselleri orijinal Flutter PNG'lerin yan yana birleştirilmesidir;
HTML veya AI sahnesi değildir.

Mevcut çalışma ağacı zaten 06B olduğundan tekrar patch uygulamayın. Yardımcı,
reverse-check ile bu durumu tespit eder. Başka bir 06A kopyasında:

```powershell
Set-Location -LiteralPath 'C:\dev\sail-and-solve'
git status --short
& 'C:\Users\hdgn5\Downloads\SailSolve-06B-Uygula.ps1'
# İstenirse format/analyze ve hedefli testlerle:
& 'C:\Users\hdgn5\Downloads\SailSolve-06B-Uygula.ps1' -Verify
```

Yardımcı patch dosyasını/dalı kontrol eder, `git apply --check` başarısızsa durur;
başarılıysa uygular, sonra diff kontrolü yapar. 06A eksikse kullanıcı değişikliklerini
temizlemek yerine durur. Commit, push veya yeni geliştirme aşaması başlatmaz.

Fiziksel cihaz/emülatör bağlı değil (`adb devices -l` boş). PNG'ler HTML/AI değil,
gerçek Flutter tester render tree'sinden DPR=1 RepaintBoundary çıktısıdır. Cihaz
FPS, GPU frame süresi, enerji ve canlı ağ koşulları ölçülmedi. Test süreleri FPS
veya cihaz performansı olarak sunulmaz. Chrome/CanvasKit ve iOS build doğrulaması
bu görevin kanıtı değildir; yapılmış gibi raporlanmaz.
