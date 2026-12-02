# Sail & Solve — Bölüm verisi ve domain sözleşmesi

## Durum

GC-03 otomatik Sort Puzzle kaynak modelini genişletir. Tam JSON/parser, üretim boyut
tablosu veya oynanabilir örnek bölüm eklenmez. Aşağıdaki tablo mevcut Dart API'sidir.

| Model | Güncel veri ve doğrulama |
| --- | --- |
| `EntityId` | Opak, boş/kenar boşluklu/ASCII kontrol karakterli olmayan kimlik; normalizasyon veya rastgele üretim yok. |
| `CargoSize` | `id`, pozitif tamsayı `capacityUnits`, pozitif/sonlu `weight`. Boyutların sayısı/değerleri bölümden gelir. |
| `CargoProperties` | İsteğe bağlı `colorId`, `categoryId`, çevrimdışı `wordId`, değişmez/tekrarsız `featureIds`. Henüz özellik eşleştirme semantiği yoktur. |
| `CargoContainer` | `id`, `size`, `properties`, isteğe bağlı orijinal `sourceWagonId`; ağırlık/tüketim size tanımından okunur. Grid/yönelim gerekmez. |
| `ShipCapacity` | Pozitif tamsayı `totalUnits`, pozitif/sonlu `maxWeight`; manuel alan/kat koordinatı içermez. |
| `Ship` | `id`, `capacity`, değişmez/tekrarsız `loadedCargo`, `acceptanceConditionIds`; kullanılan/kalan kapasite ve ağırlık türetilir. |
| `LoadingPoint` | Sabit kimlik; atama/kuyruk/sıralama algoritması GC-04'e bırakılır. |
| `TemporaryStorage` | `id`, pozitif tamsayı `capacity`, alttan üste sıralı değişmez cargo; tüketilen/kalan birim türetilir. |
| `Wagon` | `id`, cargo, isteğe bağlı `gridSize`, `access`, `status`, değişmez `removedCargoIds`; canlı/kaldırılmış kimlikler çakışamaz. |
| `WagonCargoAccess` | `cargoId`, `isVisible`, değişmez `blockedBy`, isteğe bağlı `position`, negatif olmayan `layer`; fizik simülasyonu değildir. |
| `Train` | `id`, sıralı/değişmez wagons, `flowPolicy`; aktif/bekleyen/ayrılmış vagonlar listeden türetilir. |
| `WagonFlowPolicy` | `allAtStart` veya pozitif yapılandırılmış `activeWagonLimit` ile `sequential`. Sabit aktif adet yoktur. |
| `TrainYard` | Değişmez trains; tren/vagon/bilinen yük kimlikleri ve boyut tanımları trenler arasında doğrulanır. |
| `CargoSource` | Kaynak tren/vagon/sıra ve canlı yük veya kaldırılmış kimlik için türetilmiş salt-okunur sorgu görünümü. |
| Yardımcı geometri | Pozitif `GridSize`, negatif olmayan yerel `GridPosition`, dört `CargoRotation`. Oyun kapasitesi veya manuel gemi kontrolü değildir. |
| Mod/zorluk | Journey/Endless; kolay/orta/zor/uzman. Sayısal zorluk formülü yoktur. |

## Kapasite ve ağırlık

Teknik temsil kapasitede pozitif tamsayı kuantumları kullanır. Bu birim hücre,
konteyner adedi veya 1/2/3 boyut tablosu değildir; bölüm istediği pozitif tüketimi
tanımlar. Daha ince ölçek gerekiyorsa bütün ilgili kapasite/tüketimler aynı
ölçekte verilmelidir. Sabit üretim boyutları, dönüşüm oranı veya üst sınır uydurulmaz.

Kullanılan birim yük tüketimleri toplamı; kalan birim toplam eksi kullanılandır.
Gemi ve depo toplamı aşamaz. Kapasite hedefi tam eşitliktir; bu, otomatik ayrılma
kararı değildir. Ağırlık ayrı değerlendirilir ve tek başına doluluk hedefi değildir.
Boyut aynı zamanda ağırlığı belirler; serbest konteyner ağırlığı yoktur. Aynı
aggregate/tren/aday havuzunda aynı boyut ID'sinin çelişen tanımı reddedilir.
Tam bölüm kataloğunun doğrulanması gelecekteki bölüm validator'ına aittir.

Ağırlıklar mevcut `num` temsiliyle sonlu ve pozitiftir; fiziksel birim, üretim
tablosu, sınıflandırma eşiği ve kalıcı sayısal hassasiyet politikası henüz seçilmez.
GC-02 örtük epsilon/tolerans eklemez. Temsil edilemeyen toplam geçersiz veridir.

## Koşullar ve kaynak verisi

Koşul kimlikleri ileride GC-06 tarafından yorumlanacak birden çok veya birleşik
kuralı referanslayabilir. Liste sırası AND/OR veya öncelik anlamına gelmez.
Checker yokken koşullu kabul belirsiz olarak raporlanır; otomatik kabul edilmez.
Kelime/anlam verisi önceden hazırlanmış çevrimdışı kataloğa aittir; API çağrısı yoktur.

Kaynak vagon ID'si tarihsel kaynaktır; güncel konum gibi yeniden yazılmaz.
Yük vagondayken verilmiş kaynak ID'si üyelikle eşleşmelidir. Kaynak tren/vagon
ilişkisi ve sıra ayrı bağımsız alanlarda tutulmaz; sahiplikten türetilir.

## VG01–VG06 kaynak verisi

GC-02'nin eksik erişim bildirimi belirsizliği, temel VG04 kapsamında değişmiştir:
belirtilmeyen ilişki görünür/engelsiz olarak tamamlanır. İlişki listesi kanonik yük
sırasına getirilir. Engellenen yükün bütün tanımlı eşleştirme verisi görünürdür.
`isVisible:false` temel GC-03 wagon verisinde desteklenmeyen yapılandırmadır;
özel gizleme/seçim/açılma davranışı icat edilmez. Gemi ipuçları ayrı kalır.

Her yükün en fazla bir doğrudan engelleyicisi vardır. Bir engelleyici birden çok
yükü engelleyebilir. Çoklu bloker politikası açık olduğundan bir yüke iki farklı
bloker verilmesi reddedilir. Kendine, bilinmeyen veya başka vagon/tren yüküne
referans, yinelenen ilişki ve döngü açık hata üretir; sessiz düzeltme yapılmaz.

İsteğe bağlı anchor ve layer yan yana/üst üste başlangıç düzenini taşır.
Grid verilmişse anchor sınır içinde olmalıdır. Çarpışma/footprint/döndürme
simülasyonu yoktur; mantıksal engel yalnızca bölümün doğrudan ilişkisinden gelir.

`Train.initial` yeni başlangıç için aktif ve kaldırma geçmişi olmayan wagon
tanımlarını alır; politikaya göre ilk N veya bütün vagonları aktive eder.
`Train` snapshot constructor'ı yaşam durumunu doğrular: sıralı akışta gelmemişler
son ek, aktif sayısı yapılandırılmış üst sınır içinde, ayrılmış vagonlar boştur.
Boş yeni aktive edilmiş vagon sonraki açık akış adımında işlenir; özyinelemeli
otomatik atlama yoktur. Boş tren ve mevcut verinin sonlanması desteklenir.

`removedCargoIds` yalnızca aynı yükün ikinci kaldırılmasını ayıran kimlik makbuzudur;
canlı üyelikle çakışamaz, henüz gelmemiş vagonda bulunamaz ve başka vagonun
canlı/kaldırılmış kaydıyla tekrar edemez. Tam oyun geçmişi veya global konum değildir.

Sorgu sırası tren listesi→vagon listesi→yük listesidir. Kalan adet/birimler tüm
henüz kaldırılmamış vagon yüklerini, aktif adet yalnızca aktif vagonları kapsar.
Hacim için yeni fiziksel formül veya Endless üretim eşiği atanmaz.

## Henüz şeması/algoritması olmayanlar

İki onaylı vagon politikası uygulanır; daha ileri tren/yük üretim düzeni açık kalır.
GS01–GS03 ve DP01–DP04 hedef/depo/kuyruk tasarımı onaylıdır, yürütmesi bu görevde yoktur.
Üç nokta ataması/FIFO; rezervasyonlar; AND/OR ifadeleri ve ipuçları; bağlı grup komutları;
Cargo Balance'ın otomatik yükleme yaklaşımı; dönüşüm tarifi/orijinal kökeni;
Journey/Endless kayıt ve hedef verileri henüz tam bölüm şemasına dönüştürülmez.
Gizli özellikler yine başlangıçta belirlenir. Ücretli yardımsız çözülebilirlik ve
çözücü zaman aşımının bilinmeyen sonuç olması korunur.
