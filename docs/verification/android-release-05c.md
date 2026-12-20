# 05C — Android release teknik kapanış

20 Aralık 2026 · `develop` · HEAD `d52550aa64c0ef740610aa91e58b4ad2c2acda78`.
05A/05A-2/05B yerel çalışması ve eski kanıtlar korundu.

## Kök neden ve kalıcı düzeltme

05B logundaki `:firebase_core:lintVitalAnalyzeRelease` / `JavaDocParser.parseDataItem`
`NoSuchMethodError: java.util.List.removeLast()` hatası, **AGP 9.3.1 ile gelen lint
kitaplığının JDK 17 üzerinde Java 21 API'sini çağırmasıdır**. Google bu hatayı
**#522845800** olarak kaydetmiş ve **AGP 9.3.2** ile düzeltmiştir.
[Resmî AGP düzeltme ve uyumluluk kaydı](https://developer.android.com/build/releases/agp-9-3-0-release-notes).

Tek build kaynak değişikliği: `apps/mobile/android/settings.gradle.kts` içinde
AGP **9.3.1 → 9.3.2** ve ilgili hata numarasını açıklayan yorum. Lint açık;
task dışlama, hata bastırma veya baseline ekleme yok. Yeni JDK kurulmadı.
05B'nin JDK 21 önerisi bu upstream patch bilgisiyle güncellenir: **JDK 17 mevcut
AGP hattında desteklenir; JDK yükseltmesi bu hatanın zorunlu çözümü değildir.**

| Bileşen | Son yapılandırma |
|---|---|
| Flutter / Dart | 3.50.1 / 3.14.0, değişmedi |
| Gradle wrapper / gerçek JVM | 9.5.0 / Temurin 17.0.4.1, değişmedi |
| AGP | 9.3.2, yalnızca hataya yönelik patch |
| Kotlin plugin / bytecode hedefi | 2.4.20 / JVM 17, değişmedi |
| Android SDK | compile 37, target 36, min 24; Build Tools 36.0.0 |

AGP'nin resmî minimumları Gradle 9.5.0/JDK 17'dir. Kotlin'in
[yayımlanmış test matrisi](https://kotlinlang.org/docs/gradle-configure-project.html)
2.4.20 için AGP 9.3.1'e kadardır; bu nedenle 9.3.2 patch'iyle uyum yalnızca
tabloya dayanarak varsayılmadı: mevcut Kotlin ile iki gerçek release build geçti.
Kotlin/Flutter/Gradle veya pubspec/lock sürümleri yükseltilmedi.

Mevcut sağlıklı JDK, önceki `build/android-build-gate/session-env.ps1` ile yalnızca
build sürecinde seçilir. Geçici APPDATA, iki Gradle işçisi ve 2 GB heap kullanılır;
global Flutter JDK ayarı/PATH/JAVA_HOME veya SDK kaynakları değiştirilmez.

## Build ve artifact doğrulaması

**Release teknik engeli kapandı.** Her artifact için yalnızca bir build çalıştırıldı;
ikisinin de exit kodu **0**. Kanıtlar `build/android-release-05c/` altında.

| Komut / çıktı | Gerçek sonuç | Boyut |
|---|---|---|
| `flutter build apk --release --no-pub` · [APK](../../apps/mobile/build/app/outputs/flutter-apk/app-release.apk) | PASS; Gradle 488,1 sn | **107.362.140 byte / 102,389 MiB** |
| `flutter build appbundle --release --no-pub` · [AAB](../../apps/mobile/build/app/outputs/bundle/release/app-release.aab) | PASS; Gradle 31,3 sn | **101.755.288 byte / 97,041 MiB** |

SHA-256:

- APK: `ea1612c7293090dffaa134be16457cbcd5eae29678dc3a9830bf7098ef17b4e5`
- AAB: `dc8c6dbabddf79ff2573f8efa9efe4ecd84773e07f2be44266690fcc1204c88f`

APK `apksigner verify` PASS, **v2 imza**; AAB `jarsigner -verify` PASS,
**jar verified**. Her ikisinin imzası mevcut **Android Debug** sertifikasıdır,
SHA-256 `9acfab5a0eead04c5e01245127582988ae2451be0a866d985861d7d70a418593`.
**Yerel release artifact'leri Play upload imzalı değildir.** AAB kontrolündeki
self-signed/PKIX trust, timestamp yokluğu ve POSIX attribute uyarıları korunur;
imza bütünlüğü doğrulaması bunların veya store kabulünün onayı değildir.

Son ek kontroller:

- AGP'nin gerçek classloader'ındaki bundletool `ValidateBundleCommand`: **PASS**.
- Gradle gerçek modeli: AGP **9.3.2**, daemon Java **17.0.4.1**, minify/shrink
  **true**, debuggable/jniDebuggable **false**, lintCheckReleaseBuilds ve
  lintAbortOnError **true**. App lint disable kümesi boş. Firebase'in yeni
  `lint-issues.xml` kaydı **lint 9.3.2**; eski InvalidPackage ayarı değiştirilmedi.
- Yeni R8 `mapping.txt`, `usage.txt` ve resource raporları oluştu; APK MainActivity
  DEX'inde R8 map ID'si var. R8 veya lint atlanmadı.
- APK/AAB **armeabi-v7a, arm64-v8a, x86_64** içerir. Toplam **12 native .so**,
  iki artifact arasında birebir aynı. Her ABI'de AOT `libapp.so` var; debug
  kernel/VM snapshot assetleri yok.
- APK `zipalign -c -P 16 -v 4`: **PASS**; 64 bit ELF LOAD/RELRO 16 KB kontrolü
  başarısızlığı **0**. Bu, [Android'in statik hizalama kontrolüdür](https://developer.android.com/guide/practices/page-sizes);
  gerçek 16 KB cihazda çalıştırma testi değildir.
- Store guard: `SAIL_STORE_BUILD=true` + `:app:signingReport`, özel dosya yokken
  beklenen **exit 1**, `Store build requires private android/key.properties`.
  Koruma kaldırılmadı; debug fallback yapılmadı.

Loglar: `apk-release-build.log`, `aab-release-build.log`, `*-metadata.json`,
`*-signature.log`, `release-model.json`, `manifest-check.json`,
`gradle-release-verification-closure.log`, `store-signing-guard.json`.
Geçici ek doğrulama betiğinin ilk iki hatası (included build'de `:app` olmaması,
JavaExec classpath eksikliği) önceki probe loglarında tutuldu. Yalnızca ignored
betik düzeltildi; son model/bundle doğrulaması **exit 0**, ürün build'leri tekrar
çalıştırılmadı. APK dump'ındaki kaçışsız `&`, yalnızca XML okuma sırasında
normalize edildi; imzalı artifact değiştirilmedi.

## Yayın yapılandırması

- Yerel identity **com.example.mobile**, sürüm **0.1.0+1**, ad **Sail & Solve**.
  Bunlar değiştirilmedi; Play için onaylanmış kalıcı kimlik/sürüm sayılmaz.
- Mevcut store modu `SAIL_STORE_BUILD=true`, özel `key.properties`, onaylı ID ve
  upload imzası ister; debug fallback koruması korunur. Özel dosya/anahtar yok;
  yeni kimlik, anahtar veya sağlayıcı bilgisi oluşturulmadı.
- Telefon kısa kenar `<600dp` portrait, tablet yönü serbest; MainActivity değişmedi.
- Geliştirme örnekleri, boş liste geliştirme girişi ve `/prototype` route'u mevcut
  `kDebugMode` korumasındadır; release modunda bu const false'dur. Kaynak koruması
  incelendi; cihazda release UI erişim testi yapılmadı. AOT string havuzlarında
  `Development examples` metni hâlâ bulunur: metinlerin tamamının çıkarıldığı veya
  dizge varlığının çalışabilir bir debug girişi gösterdiği iddia edilmez.
- Debug AdMob App ID ve localhost cleartext ayarı yalnızca debug manifestindedir.
  Bildirim/reklam otomatik başlatma ve backup dışlama korumaları korunur.
- Gerçek APK manifestinde **14 izin** var: internet/network, bildirim/boot,
  WAKE_LOCK/VIBRATE, BILLING, AD_ID/üç AdServices izni, FCM RECEIVE,
  FOREGROUND_SERVICE ve uygulamaya özel receiver izni. `debuggable=true`,
  localhost network config, açık cleartext override ve test AdMob App ID yok.
  FCM auto-init/analytics false; Ads init provider kaldırılmış. Data Safety/
  consent/hukuk beyanları bu build ile onaylanmaz.
- Flutter plugin'in mevcut release ayarı R8 minify + resource shrinking ve optimize
  ProGuard kurallarını etkinleştirir. Yeni optimizasyon/keep politikası eklenmedi.

## Kapsam ve kalan kapılar

Dart/Core, onboarding, ekonomi, kayıtlar ve assetler değiştirilmediği için
**1289 PASS / 20 mevcut SKIP / 0 FAIL** referansı korundu; tam Flutter regresyonu
tekrar çalıştırılmadı. Debug APK yeniden üretilmedi, yeni görüntü alınmadı.

`integrity-final.json`: başlangıca göre **0 üretim Dart farkı**, **148 Core Dart
(75 lib)**, **711 asset**, **8 pubspec/lock** ve eski debug APK hash'i aynı.
Önceki raporlar, kanıtlar ve HEAD korundu; `git diff --check` temiz. Dart
analyze/format sonucu yeniden çalıştırılmış gibi sunulmaz; bu dosyalar değişmedi.
Bu görevin tracked kaynak değişikliği yalnızca `settings.gradle.kts`, yeni belge
bu rapordur. Ignored `android/local.properties` buildMode release olarak otomatik
güncellendi; elle SDK/JDK yolu değiştirilmedi. Geçici betikler/loglar build altındadır.

`adb devices -l`: bağlı cihaz yok; açılış/rotation/pause/arka plan, native ABI ve
16 KB runtime testleri **yapılmadı**. Eski DSL/builtInKotlin/applicationVariants
deprecation uyarıları mevcut; bu görevde AGP 10 geçişi veya uyarı bastırma yapılmadı.

Store onayı; gerçek application ID/upload key, Play Console/sağlayıcı ayarları,
cihaz/sandbox ve hukuk/veri güvenliği kapılarına bağlıdır. Bunlar sağlanmadıkça
yerel release artifact'i yayın onayı değildir. Commit/push/yayın yapılmaz.

Tekrar üretim için önce mevcut oturum bootstrap'ı dot-source edilir, ardından
`apps/mobile` içinde yukarıdaki iki komut çalıştırılır. Global Flutter JDK ayarı
aynı kaldığından normal terminalde bu JDK seçimi hâlâ gereklidir. Sonraki gerçek
kapılar kalıcı application ID/upload imzası, store/provider ayarları, cihaz
doğrulaması ve hukuk/veri güvenliği beyanlarıdır; yeni geliştirme aşaması başlatılmadı.
