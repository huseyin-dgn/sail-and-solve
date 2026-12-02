# Sail & Solve — Mimari

## Temel sınırlar

`apps/mobile` Flutter uygulamasıdır; mevcut Application/Infrastructure/Presentation,
yerel profil kaydı ve ARB dilleri korunur. `packages/game_core` saf Dart'tır;
Flutter, Flame, platform depolaması, grafik, animasyon ve widget durumuna bağımlı değildir.
Yeni bağımlılık yoktur. Gelecek oyun kaydı mevcut profil deposundan bağımsız kalır.
Public giriş `package:game_core/game_core.dart` ve `gameCorePackageName` korunur.

## GC-02/GC-03 veri modeli

- `CargoSize`: bölümce sağlanan opak boyut kimliği, pozitif kapasite birimleri ve
  pozitif/sonlu ağırlık. `CargoContainer` bunları tanımdan okur; bağımsız ağırlık override'ı yoktur.
- Konteyner özellikleri renk, kategori, çevrimdışı kelime/anlam ve diğer özellik
  kimliklerini taşır. Veri taşımak, eşleştirme kurallarını uygulamak değildir.
- `ShipCapacity` toplam birim ve maksimum ağırlıktır; gemi ızgarası değildir.
- `Ship` yüklü konteynerleri/kabul koşulu referanslarını ve türetilmiş kullanılan,
  kalan kapasite/ağırlık değerlerini taşır. Bozuk aggregate construction reddedilir.
- `TemporaryStorage` aynı kapasite birimleriyle tutarlı, değişmez LIFO snapshot'ıdır.
- `WagonCargoAccess` doğrudan engel ve başlangıç anchor/kat verisini taşır.
  Temel yüklerin özellikleri görünürdür; erişim aktiflik ve doğrudan engelden türetilir.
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
GS01 artık onaylıdır: tek uygun gemi otomatik, çok uygun gemide oyuncu seçimi.
Bu tasarımın yürütülmesi GC-03'e eklenmemiştir; aday sırası öncelik değildir.
Aday havuzunun kendi içinde yinelenen yüklü kimlikleri ve çelişkili boyut
tanımları yine temel veri hatasıdır; seçilen yükün bilinen boyut tanımıyla
çelişkisi boş bir gemide kabul edilerek atlanamaz.

`CargoLoading.tryLoad` kabulde yeni bir gemi snapshot'ı, ret veya bekleyen
eşleştirmede aynı gemiyi döndürür. Kaynak yükü silmez, global oyun durumuna commit
etmez, hamle tüketmez ve gemi ayrılmaz. Bu API tam taşıma komutu değildir;
gelecekte yetkili motor kaynak/hedef değişimini atomik olarak uygulayacaktır.

## GC-03 kaynak ve akış davranışı — uygulandı

`TrainYard` mevcut `Train`/`Wagon` modellerini sahiplenir; paralel tren sınıfı veya
global gemi/depo konum yöneticisi değildir. Tren, vagon ve bilinen yük kimlikleri
çakışamaz; boyut tanımları trenler arasında da tutarlı olmalıdır. Kaynak tren,
vagon ve sıra `CargoSource` sorgu görünümünde bu tek sahiplik ağacından türetilir.
`CargoContainer.sourceWagonId` verilmişse mevcut vagon üyeliğiyle eşleşmelidir.

Wagon yaşam durumu `notArrived/active/departed`; vagon sırası yalnızca Train'in
listesindedir. Ayrılmış vagon boş olmalıdır. Temel VG04 verisinde eksik erişim
bildirimi görünür/engelsiz olarak tamamlanır; açıkça gizli yük yapılandırması
desteklenmeyen veri olarak reddedilir, yeni gizli yük kuralı uydurulmaz.

`CargoAccessibility` seçim/engel/scope sorgularını deterministik tren→vagon→yük
sırasıyla verir. Engel grafiği sadece doğrudan referanslara dayanır; fizik motoru
yoktur. Kendine/eksik/vagon dışı referans, yinelenen ilişki ve döngü reddedilir.
Döngü kontrolü iteratiftir; çoklu doğrudan bloker henüz desteklenmez.

`CargoRemoval.tryRemove` erişilebilir aktif yük için yalnızca yeni kaynak yard
snapshot'ı önerir; eski snapshot değişmez. Yük üyeliği kaldırılır, sadece o ID'ye
referanslar temizlenir, yeni erişilebilir yükler ve boşalma bilgisi döner.
Kimlik-only `removedCargoIds`, tekrar kaldırmayı `alreadyRemoved` olarak ayırır;
undo, global konum veya oyun geçmişi değildir. Başarısız sonuç aynı yard'ı döndürür.
Domain kodları ve bloker ID'leri UI metinlerinden ayrıdır; tur/hamle motoru yoktur.

`Train.initial` temiz bölüm verisinden tüm-vagonlar veya yapılandırılmış aktif
sınırla sıralı başlangıcı kurar. `TrainFlow.advance` ayrı bir mantıksal adımdır:
o trende boş aktifleri ayırır, açılan slotları kendi sırasındaki bekleyenlerle
doldurur. Başka trenin snapshot'ı korunur. Yeni aktive edilen boş vagon aynı
çağrıda tekrar atlanmaz; sonraki açık akış değerlendirmesine bırakılır.

Kaynak kaldırma ile akış değerlendirmesi bilerek ayrıdır. Gerçek hedef doğrulaması
ve kaynak/hedef commit'i olmadan bu yardımcılar mobil uygulamaya bağlanmaz.
Future Move yükü gerçekten kaldırılmadan, sadece bekletilerek diğer yükleri açmaz;
kilit/zamanlayıcı motoru ve grup bütünlüğü kontrolleri ileriki görevlere aittir.

Kalan yük sayısı ve tüketim birimleri aktif+henüz gelmemiş yüklerden türetilir;
aktif yük sayısı ayrıca sunulur. Bunlar fiziksel m³ veya global dünya kazanma
sayacı değildir; Endless üretim algoritması uygulanmaz.

## Determinizm ve değişmezlik

Listeler/setler kopyalanarak değişmez tutulur. Kimlikler, aynı boyut kimliğinin
tanım tutarlılığı ve koleksiyon bütünlüğü doğrulanır. Sayaçlar dışarıdan verilmez;
yüklü veriden türetilir. Kapasite sınırı toplamadan önce kontrol edilerek tamsayı
taşması önlenir; sonlu olarak temsil edilemeyen ağırlık toplamı reddedilir.
Rastgele üretim, zaman/animasyon bağı, gizli hedef seçimi veya tolerans eklenmez.

## Sonraki işler

Tek yetkili motor yaklaşımı korunur. GC-04 gemi/FIFO,
GC-05 depo komutları, GC-06 eşleştirme ve GC-07 global taşıma ayrı kapsamlardır. Future Move,
rezervasyonlar, grup taşıması, Cargo Balance, dönüşüm, undo/kontrol noktaları ve
çözücü bu görevde uygulanmaz. Görsel otomatik istifleme presentation veya ayrı
yerleşim bileşenine ait olabilir; Core piksel/Blender konumu bilmez.
