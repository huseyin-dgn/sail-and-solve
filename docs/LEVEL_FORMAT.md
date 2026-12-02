# Sail & Solve — Bölüm verisi ve domain sözleşmesi

## Durum

GC-02 Revised otomatik Sort Puzzle modelidir. Tam JSON/parser, üretim boyut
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
| `Wagon` | `id`, cargo, isteğe bağlı yardımcı `gridSize`, cargo başına isteğe bağlı erişim bildirimi. Üye kimlikleri tekrarlanamaz. |
| `WagonCargoAccess` | `cargoId`, `isVisible`, değişmez `blockedBy`; kendine/aynı vagonda olmayan yüke referans reddedilir. |
| `Train` | `id`, değişmez/tekrarsız wagons; aynı yük iki vagonun sahibi olamaz. |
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
Erişim bildirimi olmayan yük için görünür/erişilebilir sonucu varsayılmaz.
Görünür yük engellenmiş olabilir; görünürlük, engel çözümü değildir. Bloker
grafiğinin çözümü/döngü politikası, yerleşim, kaldırma ve gizli yük açılması GC-03'tür.

## Henüz şeması/algoritması olmayanlar

Tren/yük geliş düzeni, otomatik hedef önceliği ve depo yönlendirmesi; üç nokta
ataması/FIFO; rezervasyonlar; AND/OR ifadeleri ve ipuçları; bağlı grup komutları;
Cargo Balance'ın otomatik yükleme yaklaşımı; dönüşüm tarifi/orijinal kökeni;
Journey/Endless kayıt ve hedef verileri henüz tam bölüm şemasına dönüştürülmez.
Gizli özellikler yine başlangıçta belirlenir. Ücretli yardımsız çözülebilirlik ve
çözücü zaman aşımının bilinmeyen sonuç olması korunur.
