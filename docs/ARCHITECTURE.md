# Sail & Solve — Mimari

## Temel sınırlar

`apps/mobile` Flutter uygulamasıdır; mevcut Application/Infrastructure/Presentation,
yerel profil kaydı ve ARB dilleri korunur. `packages/game_core` saf Dart'tır;
Flutter, Flame, platform depolaması, grafik, animasyon ve widget durumuna bağımlı değildir.
Yeni bağımlılık yoktur. Gelecek oyun kaydı mevcut profil deposundan bağımsız kalır.
Public giriş `package:game_core/game_core.dart` ve `gameCorePackageName` korunur.

## GC-02 Revised veri modeli

- `CargoSize`: bölümce sağlanan opak boyut kimliği, pozitif kapasite birimleri ve
  pozitif/sonlu ağırlık. `CargoContainer` bunları tanımdan okur; bağımsız ağırlık override'ı yoktur.
- Konteyner özellikleri renk, kategori, çevrimdışı kelime/anlam ve diğer özellik
  kimliklerini taşır. Veri taşımak, eşleştirme kurallarını uygulamak değildir.
- `ShipCapacity` toplam birim ve maksimum ağırlıktır; gemi ızgarası değildir.
- `Ship` yüklü konteynerleri/kabul koşulu referanslarını ve türetilmiş kullanılan,
  kalan kapasite/ağırlık değerlerini taşır. Bozuk aggregate construction reddedilir.
- `TemporaryStorage` aynı kapasite birimleriyle tutarlı, değişmez LIFO snapshot'ıdır.
- `WagonCargoAccess` görünürlük ve doğrudan engelleyen kimliklerini ayrı saklar.
  Erişilebilirlik çözümü, yük kaldırma/açılma ve geliş düzeni GC-03'e aittir.
- `GridSize`, `GridPosition`, `CargoRotation` yardımcı geometri olarak korunur.
  Konteyner/gemi kabulü bunları gerektirmez; `Wagon.gridSize` isteğe bağlıdır.

Manuel gemi yerleşimi ve oyuncu döndürme mimarisi paralel olarak sürdürülmez.
Eski constructor alanları kontrollü olarak değiştirilmiştir; eski yaklaşımı
yaşatan grid-kapasite veya serbest ağırlık uyumluluk yolu eklenmemiştir.

## Kabul ve sınırlı snapshot yükleme

`CargoAcceptanceValidator.evaluate` null/eksik giriş, çelişkili boyut tanımı,
aynı gemide yinelenen yük, boş kapasite ve ağırlık sınırını kontrol eder.
Sonuç anlamlı enum nedenleri taşır. Kapasite/ağırlık constructor'ları temel
geçersiz değerleri, gemi/depo constructor'ları tutarsız mevcut toplamları reddeder.

`CargoMatchingCheck` GC-06 için saf/deterministik callback bağlantısıdır.
Koşul referansı olup checker bulunmuyorsa sonuç `requiresMatching` olur;
gemiye yüklenmiş gibi gösterilmez. AND/OR, renk veya anlam değerlendirmesi yoktur.

`evaluateCandidates` bütün gemilerin değerlendirmelerini girdi sırasıyla verir.
Bu sıra hedef önceliği değildir; tek uygun aday varsayımı veya first-fit seçimi yoktur.
Aktif filo doğrulaması/global sahiplik/üç gemi sınırı GC-04'ün sorumluluğudur.
Aday havuzunun kendi içinde yinelenen yüklü kimlikleri ve çelişkili boyut
tanımları yine temel veri hatasıdır; seçilen yükün bilinen boyut tanımıyla
çelişkisi boş bir gemide kabul edilerek atlanamaz.

`CargoLoading.tryLoad` kabulde yeni bir gemi snapshot'ı, ret veya bekleyen
eşleştirmede aynı gemiyi döndürür. Kaynak yükü silmez, global oyun durumuna commit
etmez, hamle tüketmez ve gemi ayrılmaz. Bu API tam taşıma komutu değildir;
gelecekte yetkili motor kaynak/hedef değişimini atomik olarak uygulayacaktır.

## Determinizm ve değişmezlik

Listeler/setler kopyalanarak değişmez tutulur. Kimlikler, aynı boyut kimliğinin
tanım tutarlılığı ve koleksiyon bütünlüğü doğrulanır. Sayaçlar dışarıdan verilmez;
yüklü veriden türetilir. Kapasite sınırı toplamadan önce kontrol edilerek tamsayı
taşması önlenir; sonlu olarak temsil edilemeyen ağırlık toplamı reddedilir.
Rastgele üretim, zaman/animasyon bağı, gizli hedef seçimi veya tolerans eklenmez.

## Sonraki işler

Tek yetkili motor yaklaşımı korunur. GC-03 vagon erişimi, GC-04 gemi/FIFO,
GC-05 depo komutları, GC-06 eşleştirme için ayrı kapsamlar gerekir. Future Move,
rezervasyonlar, grup taşıması, Cargo Balance, dönüşüm, undo/kontrol noktaları ve
çözücü bu görevde uygulanmaz. Görsel otomatik istifleme presentation veya ayrı
yerleşim bileşenine ait olabilir; Core piksel/Blender konumu bilmez.
