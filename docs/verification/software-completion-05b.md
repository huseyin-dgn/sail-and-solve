# 05B — Yazılımsal tamamlama ve yayın hazırlığı

20 Aralık 2026 · `develop` · başlangıç HEAD: `d52550aa64c0ef740610aa91e58b4ad2c2acda78`.

Bu rapor mevcut oturumun yerel kapsamını kaydeder. 05A/05A-2 yeniden uygulanmadı;
başlangıç referansı **1284 PASS / 20 mevcut skip / 0 FAIL** seri koşusudur.
Önceki yerel değişiklikler korunur; commit, push veya yayın yapılmaz.

## Kapsam ve sınıflandırma

Kaynaklar: [güncel onboarding teslimi](onboarding-05a.md),
[yol haritasının en yeni kayıtları](../DEVELOPMENT_ROADMAP.md),
[Step 02 açık kapıları](step02-software-completion.md),
[Android kimlik/imzalama sözleşmesi](../GC33_FINAL_01_ANDROID_SIGNING.md) ve mevcut testler.
Eski yol haritasındaki “başlanmadı” ifadeleri sonraki tamamlanma kayıtlarının yerine kullanılmadı.

| Kategori | Güncel kapsam |
|---|---|
| Tamamlandı | 05A/05A-2; yerel Journey/Endless ilerlemesi, kayıt, XP, ödül/cüzdan defteri, tekrar ödül engeli, profil ayrımı, mevcut üretim/solver altyapısı. Bu oturumda yeniden geliştirilmedi. |
| Kısmen tamamlandı | 05B yerel yazılım ve Android release kalite kapıları; yayın kabulü, cihaz/platform davranışı ve ticari denge bununla tamamlanmış olmaz. |
| Uygulanmadı | GC-35/GC-36 ve yeni tasarım/içerik aşaması; tanımlanmamış özellik eklenmedi. Cold-offline PWA ilk kurulum kanıtı halen yok. |
| Harici servis gerektiriyor | Gerçek Play/Apple doğrulama ve sağlayıcı mutabakatı, AdMob/RTDN, FCM/APNs, hosted CI, üretim TLS/ingress/MFA/roller ve kapasite doğrulaması. Mevcut kapalı sağlayıcılar açılmadı. |
| Fiziksel cihaz gerektiriyor | Android/iOS açılış, telefon döndürme, arka plan, bildirim, yerel klavye/SafeArea, FPS/RAM/termal ölçümler ve store sandbox akışları. |
| Kullanıcı kararı gerektiriyor | Kalıcı application ID, upload anahtarı/hesaplar, ticari XP/ödül/fiyat dengesi, hukuk/veri güvenliği beyanları, retention/refund ve bağımsız kurtarma operasyonu. Değer veya kimlik bilgisi uydurulmadı. |

## Doğrulanmış sorunlar ve minimum düzeltmeler

### Endless: başarısız duraklatma kaydından sonra çıkış

`EndlessController.pauseAndSave()` daha önce tamamlanmış başarısız `pendingSave`
Future'ını tekrar bekliyordu. Disk yeniden yazılabilir hale gelse bile menüye
çıkış ikinci denemede yeni kayıt başlatmıyordu; ayrı teknik “Yeniden dene” düğmesi
gerekiyordu. İlk regresyon testi bu sorunu gerçek controller üzerinde üretti.

Çıkış şimdi yeni/in-flight pause kaydını bekler; tamamlanmış başarısız kayıt veya
henüz kaydedilmemiş sürüm için mevcut `save()` yolunu kullanır. Aynı anda gelen
çıkış istekleri tek pause işlemini paylaşır. Dispose/owner kaybından sonra bekleyen
çıkış yeni yazma başlatmaz. Snapshot, ödül, oturum kimliği veya ekonomi kuralları
değiştirilmedi. Yeni testler kaydı yeniden açar; pause durumunu, bitmemiş seferi,
aynı ödül/cüzdan verisini ve tek yazmayı doğrular.

### Yanlış türdeki platform kaydının korunması

SharedPreferences adaptörü `TypeError` yakalayıp `null` döndürüyordu. AppSession
bunu yeni kurulum olarak kabul ediyor, mevcut bozuk anahtar sonraki normal
yazmayla ezilebiliyordu. Yeni test gerçek adaptör + AppSession zincirinde okumanın
hatasız tamamlandığını göstererek koruma eksikliğini üretti.

Adaptör şimdi tür/okuma hatasını mevcut AppSession write-protection yoluna iletir.
Kayıt açılmadan misafir başlangıcı ve onboarding tamamlaması yazamaz; bozuk anahtar
ve başka uygulama anahtarları korunur. Mevcut açık `clearAll()` sonrasında normal
başlangıç tekrar mümkündür. Eski adaptör testindeki “yanlış tür = boş kayıt”
beklentisi bu veri koruma sözleşmesiyle güçlendirildi; test skip edilmedi veya
başarısızlığı gizlemek için gevşetilmedi. Yeni şema/kayıt formatı eklenmedi.

### Release: geliştirme sahnelerine erişim

Journey'deki “Geliştirme örnekleri”, boş bölüm listesinin geliştirme girişi ve
`/prototype` route'u release için sınırlanmamıştı. Mevcut `kDebugMode` ile yalnızca
debug'da erişilebilir hale getirildi. Debug görünümü ve onaylanan gameplay
korundu; yeni bir menü, tasarım veya alternatif akış eklenmedi. Bu sınır normal
`lib/main.dart` uygulaması içindir; ayrı geliştirici preview entrypoint'i bir store
build hedefi olarak kullanılmamalıdır.

## İlerleme, ekonomi, içerik ve stabilite kanıtı

- Mobil hedefli paket: **49 PASS**, çıkış/kayıt, gerçek Journey ilerlemesi,
  yıldızlar, legacy geçişi, profil/lease ayrımı, atomik XP/cüzdan/ödül,
  satın alma, save/reload ve üretim kampanya testleri.
- Son platform-kayıt/çıkış paketi: **10 PASS** (`storage-and-exit-final.log`).
  Önceki paketle dört çıkış testi ortaktır; toplam **55 farklı mobil hedefli test**
  geçmiştir. Tekrar koşuları başarı sayısına eklenmez.
- Core hedefli paket: **34 PASS**, mevcut reward/economy/safety, deadlock,
  gerçek bekleyen Future Move, üretim dalga deterministikliği/arşivi ve solver
  replay kanıtları. Mevcut üretim katalog testi **28 bölümün** kimlik ve içerik
  sözleşmesini kontrol eder. Her olası seed'in çözülebilirliği iddia edilmez.
- Geçerli diğer alan/taşıma/dönüşüm yollarının erken kaybı engellemesi ve gerçek
  pending Future Move'un beklenmesi mevcut testlerle korunur. Katman/polygon,
  Cargo Balance, Consequence, Linked ve vagon kuralları yeniden yazılmadı.
- Önceki iki paralel render “did not complete” sonucu yalnızca test sonlanma
  çıktısı içeriyor; assertion veya kesin kök neden yok. Önceki tekil ve seri PASS
  kaydı korunur. Test skip edilmedi, eşiği gevşetilmedi; pahalı araştırma yapılmadı.

## Android yayın hazırlığı

- Application ID yerel modda `com.example.mobile`, namespace aynı. Mevcut store
  modu `SAIL_STORE_BUILD=true` özel `key.properties`, onaylı ID ve upload key ister;
  debug imzaya fallback yapmaz. Dosya/anahtar oluşturulmadı, sırlar okunup rapora alınmadı.
- Görünen ad **Sail & Solve**, beş mevcut yoğunlukta yelkenli launcher ikonu;
  xxxhdpi PNG gerçekten açılıp kontrol edildi. Kaynak sürüm **0.1.0+1**; yayın
  sürümü/onaylı paket kimliği olarak kabul edilmedi veya değiştirilmedi.
- MainActivity'nin fiziksel kısa kenar `<600dp` telefon portrait politikası ve
  tablet serbest yön davranışı korunur. Android native kaynak değişmedi.
- Main manifest internet, bildirim ve boot receiver izinlerini içerir. Bildirim
  ve reklam otomatik başlangıcı mevcut durumda kapalıdır. Debug manifestindeki
  test AdMob kimliği ve localhost cleartext izni yalnızca debug kaynağındadır;
  release birleşmiş manifesti ayrıca kontrol edildi: test AdMob App ID,
  `debuggable`, localhost networkSecurityConfig ve açık cleartext override yok.
  Bu kontrol release ara manifestidir; üretilmiş release APK kanıtı değildir.
  Dependency manifestleri ayrıca BILLING, WAKE_LOCK, ACCESS_NETWORK_STATE,
  VIBRATE, AD_ID/AdServices, FCM RECEIVE ve FOREGROUND_SERVICE izinleri ekler.
  Sağlayıcılar kapalı olsa da bu izinler manifestte vardır; store Data Safety/
  reklam beyanları ve gerekli izin politikası yayın öncesinde kararlaştırılmalıdır.
- Secure storage/push kimliklerinin backup dışlama kuralları korunur. Gerçek
  Data Safety ve hukuk beyanları bu statik denetimle onaylanmış sayılmaz.
- Önceden bulunan Temurin 17.0.4.1, geçici `JAVA_HOME`/`APPDATA` ve 2 GB/iki işçi
  Gradle sınırı kullanılır. Global ayar, Flutter/Dart/Gradle/AGP/Kotlin veya
  dependency sürümü değiştirilmez. Doctor Android toolchain sağlıklı; Visual
  Studio uyarısı nedeniyle doctor bütünü hatasız olarak gösterilmez.
- `adb devices -l`: cihaz yok. Cihaz testleri yapılmadı; iOS build sonucu yok.

### Gerçek release build engeli

`flutter build apk --release --no-pub`: **exit 1**, 421,7 saniye.
`android-release-build.log` ve `android-release-result.json` gerçek çıktıyı saklar.
`:firebase_core:lintVitalAnalyzeRelease` içinde `JavaDocParser.parseDataItem`
`NoSuchMethodError: java.util.List.removeLast()` ile çöker. Bu metodun Java 21'de
eklendiği [resmî Java API belgesinde](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/List.html#removeLast())
kayıtlıdır; çalışan JVM Temurin 17.0.4.1'dir. Bu hata uygulama Kotlin/Dart derleme
hatası veya doğrulanmış bir oyun mantığı hatası olarak sunulmaz.

Lint kapatılmadı, task dışlanmadı, SDK/AGP/Firebase/Kotlin sürümü değiştirilmedi.
Önceden kaydedilen Java konumları ve Program Files Java/Adoptium/Android/JetBrains,
`.jdks` ve Java uzantısı dizinlerinde kullanılabilir JDK 21 bulunamadı. Yeni sistem
yazılımı kurulmadı. **Release APK üretilmedi; store build kapısı tamamlanmadı.**
Devam için uygun bir JDK 21'in sağlanması, yalnızca oturum `JAVA_HOME`/izole Flutter
ayarlarıyla lint dahil aynı release komutunun yeniden doğrulanması gerekir.
Mevcut Java/Kotlin bytecode hedefi 17 bu amaçla değiştirilmemelidir. JDK 21 ile
tam build başarısı henüz kanıtlanmadı; diğer yayın kapıları da açık kalır.

### Son kaynakla debug APK ve signing guard

`flutter build apk --debug --no-pub`: **exit 0**, Gradle **56,7 saniye**.
Başlangıç/bitiş `android-debug-result.json` içinde; APK tarihi bu başlangıçtan
sonradır. Önceki 18 Aralık APK'sı yeni build sonucu olarak kullanılmadı.

- [APK](../../apps/mobile/build/app/outputs/flutter-apk/app-debug.apk):
  **237.859.944 byte / 226,841 MiB**, SHA-256:
  `2bcb3b6887d170fd068c6ae8f6152284c4e44a68d2871009fbceabcd2158b120`.
- `apksigner verify`: exit 0, **Android Debug** sertifikası / v2 imza. Store
  dağıtım paketi değildir. Aapt ve APK DEX incelemesi exit 0.
- MainActivity gerçekten **classes17.dex** içinde tanımlıdır. APK bytecode'unda
  getRealMetrics, **600.0f**, portrait/unspecified seçimi, setRequestedOrientation
  ve onCreate/onResume/onConfigurationChanged bağlantıları doğrulandı.
- Store guard gerçek negatif kontrolü: `SAIL_STORE_BUILD=true`,
  `gradlew :app:signingReport` **exit 1**, beklenen
  `Store build requires private android/key.properties`. Özel dosya yok;
  debug fallback yapılmadığı kontrol edildi. Bu, imzalı store build PASS değildir.
- APK/manifest/signature kanıtları `apk-metadata.json`, `apk-badging.log`,
  `apk-signature.log`, `MainActivity-apk-dex.log`, `store-signing-guard.json`.
- Flutter'ın ignored `android/local.properties` içindeki build mode/version
  metadatası build sırasında otomatik güncellendi; son test sonrası dosyanın
  başlangıç SHA-256 değeriyle aynı olduğu doğrulandı. Tracked Android
  yapılandırması veya kullanıcıya ait SDK/JDK ayarı elle değiştirilmedi.

## Son kalite kapısı

Yerel kanıtlar `build/software-completion-05b/` altındadır.

| Kontrol | Gerçek sonuç / kanıt |
|---|---|
| Hedefli mobil | 55 farklı PASS; `targeted-mobile-final.log`, `storage-and-exit-final.log` |
| Hedefli Core | 34 PASS / exit 0; `targeted-core.log` |
| Tek nihai seri mobil regresyon | **1289 PASS / 20 mevcut skip / 0 FAIL**, exit 0, test süresi **9:22**; `full-regression-serial.log`, `full-regression-result.json` |
| Analyze | No issues / exit 0; `analyze-final.log` |
| Değişen Dart dosyaları | 20 dosya / 0 format değişikliği / exit 0; `format-final.log` |
| Diff | Temiz / exit 0; `diff-check-final.log` |
| Android debug | APK üretildi / exit 0; yukarıdaki metadata ve imza kanıtı |
| Android release | FAIL / exit 1; lint/JDK engeli, release APK yok |
| Store signing negatif kontrolü | Eksik özel yapılandırma beklenen exit 1 ile reddedildi |
| Cihaz / iOS / gerçek sağlayıcı | Çalıştırılmadı; PASS olarak gösterilmez |

Başlangıca göre 75 Core lib dosyası (testlerle toplam 148 Dart), 711 asset ve 8
pubspec/lock dosyası değişmedi. Onboarding/tutorial ve gameplay görsel kaynakları
korunur. Mevcut beş gameplay PNG'si başlangıç referanslarıyla piksel olarak aynı;
eski 18 onboarding PNG'sinde byte farkı yok. Ayrı onaylı ekran çekimi koşusu
yapılmadı; tam regresyondaki mevcut renderer testleri aynen çalıştırıldı.
Bu kontroller yeni bir fiziksel cihaz veya release UI görsel testi iddiası değildir.

`integrity-final.json` ve `git-status-final.txt` başlangıç/son karşılaştırmasını
kaydeder. Raporlar strict UTF-8 olarak okundu; replacement character yok, mevcut
Türkçe içerik yeniden kodlanmadı. HEAD korunur; commit/push/yayın yapılmadı.

Başlangıçtaki 1284 başarılı testin üzerine **5 yeni test** eklenmiştir: dört
çıkış/kayıt testi ve bir yanlış türde platform verisi testi. Test silinmedi veya
yeni skip eklenmedi. Önceki iki render testi bu kapsamlı seri koşuda da geçti;
paralel koşunun kök nedeni çözüldü iddiası yoktur. Son kaynağa yalnızca bu **bir**
kapsamlı seri koşu uygulandı. Ekonomi miktarı, zorluk, seed, Core veya mekanik
değişikliği yoktur.

**Yerel yazılım kapanışı tamamlandı; yayın kabulü kısmi.** Açık teknik kapı release
lint/JDK uyumsuzluğudur. Store kimliği/imzası, gerçek sağlayıcılar, hukuk, cihaz ve
hosted operasyon kapıları ayrıca açıktır; debug APK bu eksikleri kapatmaz.

## Dosyalar ve devam noktası

Bu oturumun kaynakları: `endless_controller.dart`, `presentation/app.dart`,
`journey_screens.dart`, `development_level_entry.dart`,
`shared_preferences_app_store.dart`, `local_data_test.dart`; yeni
`software_completion_05b_test.dart` ve bu rapor. Başlangıçtan gelen bütün
05A/05A-2 dosyaları ve kullanıcıya ait `rework-04d-2.md` farkı korunur.

Kısa devam kaydı: `build/software-completion-05b/progress.md`.

Sonraki oturumun ilk açık kapısı **JDK 21 ile lint dahil release build** olmalıdır.
Mevcut bootstrap önce dot-source edilip ardından yalnızca o süreçte sağlanan JDK
21'in `JAVA_HOME` ve PATH'i seçilmelidir; bootstrap'ın mevcut sabit Java 17 satırı
bu seçimden sonra yeniden çalıştırılmamalıdır. Önce `java -version` ve Gradle JVM
doğrulanır. Sonra aynı `flutter build apk --release --no-pub` komutu denenir.
Kurulum/sağlama yapılmadan bu adım başarılı kabul edilmez. Ardından kalıcı paket
kimliği/upload imzası, cihaz ve dış sağlayıcı/hukuk kapıları gelir; yeni tasarım
aşamasına geçilmez.
