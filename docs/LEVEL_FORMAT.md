# Sail & Solve — Bölüm verisi ve domain temeli

## Durum

GC-01 henüz bir JSON/bölüm dosyası şeması, parser, generator veya oynanabilir
bölüm içeriği tanımlamaz. Aşağıdaki alanlar mevcut Dart modellerinin sözleşmesidir;
diğer bölümler kesinleşmiş veri ihtiyaçları veya açık kararlardır.

## Uygulanan temel veri sözleşmesi

| Model | Alanlar ve doğrulama |
| --- | --- |
| `EntityId` | Dışarıdan gelen opak metin; boş, kenar boşluklu veya ASCII kontrol karakterli değer reddedilir. Büyük/küçük harf değiştirilmez. |
| `GridSize` | Pozitif tamsayı `width`, `height`; kare hücre cinsinden sınır boyutları. |
| `GridPosition` | Negatif olmayan tamsayı `column`, `row`; yerel sıfır tabanlı koordinatlar. Belirli bir ızgaranın sınırları henüz kontrol edilmez. |
| `CargoRotation` | Saat yönünde `degrees0`, `degrees90`, `degrees180`, `degrees270`. Boyut yönelimi yalnızca eksenleri değiştirir. |
| `CargoProperties` | Varsa doğrulanmış `colorId`, `categoryId`; grafik renk kodu veya yerelleştirilmiş etiket değildir. Alanların zorunluluğu bölüm/mekanik doğrulamasına bırakılır. |
| `CargoContainer` | `id`, temel `size`, `properties`, pozitif/sonlu `weight`, `rotation`; başlangıç yönelimi sıfırdır. |
| `Wagon` | `id`, `gridSize`, değişmez ve kimlikleri tekrarsız `cargo` listesi. Konteyner konumları henüz temsil edilmez. |
| `Train` | `id`, değişmez ve kimlikleri tekrarsız `wagons`; aynı trenin iki vagonu aynı konteyner kimliğine sahip olamaz. |
| `ShipCapacity` | `gridSize` ve pozitif/sonlu `maxWeight`; kat desteği ve doluluk hesabı içermez. |
| `Ship` | `id`, `capacity`; yük kabulü, yerleşim ve ayrılma davranışı yoktur. |
| `LoadingPoint` | Sabit noktayı tanımlayan `id`; gemi ataması ve sıralama algoritması yoktur. |
| `TemporaryStorage` | `id`, pozitif/sonlu `capacity`, değişmez/tekrarsız `cargo`; liste sırası alttan üste, son eleman üst yük olarak temsil edilir. |
| `GameMode`, `Difficulty` | `journey`/`endless`; `easy`/`medium`/`hard`/`expert`. Sayısal zorluk tanımı yoktur. |

Boş tren/vagon/depo koleksiyonlarına alt adet sınırı konulmaz. Konteyner
özellikleri ilk aşamada renk/kategoriyle sınırlıdır; bu, gelecekteki kelime ve
özellik eşleştirmelerini kapsamdan çıkarmaz. Gemi üst üste yükleme politikasına
varsayılan değer atanmaz; henüz bu alanın şeması yoktur.
Eksik renk/kategori otomatik üretilmez ve gelecekte eşleşmiş sayılmaz; bağlı
grupların kesinleşmiş ortak renk/kategori koşulu ilgili validator'da doğrulanacaktır.

`weight` ve `maxWeight` bölümün aynı birimde sağlayacağı sayılardır. Bu görevde
kg gibi bir birim, boyut-ağırlık tablosu veya sınıflandırma eşiği seçilmez.
Konteyner constructor'ı ağırlığın boyuta uygunluğunu henüz doğrulayamaz.

**Depo kapasitesi:** birimi ve tüketim yöntemi açık olduğu için pozitif sayısal
miktar olarak saklanır. Mevcut model kapasiteyi konteyner adedi, hücre alanı veya
hacimle karşılaştırmaz; `cargo.length <= capacity` gibi örtük bir kural yoktur.
Kapasiteye uyum ve fiziksel geçerlilik, karar sonrasında ayrı doğrulanacaktır.

## Kesinleşmiş ileriki bölüm verisi ihtiyaçları

- Başlangıçtaki bütün yükler ve gizli özellikler; sonradan rastgele özellik üretimi yoktur.
- Boyutlar, ağırlık eşleştirmesi, fiziksel yerleşimler/engeller, gemi kapasitesi
  ve gemiye bağlı üst üste yerleşim politikası.
- Üç sabit yükleme noktası, global üç aktif gemi ve FIFO gemi sırası.
- Geçici depo kapasitesi; hamle, süre, geri alma ve gemiden depoya dönüş sınırları.
- GM01 gecikme, bekleyen işlem sınırı ve iptal hakları.
- GM02 alan/transfer yönü, transfer noktası, bekletme politikası, ortak/özel depo ve gemi erişimi.
- GM03 bağlı grup üyeleri; GM04 izinli denge farkı ve dengesiz yük kabul politikası.
- GM05 sınırlı haklar, geçerli tarifler ve orijinal yük kökeni.
- Birden fazla kabul koşulu, AND/OR bağları, çevrimdışı anlamsal kelime ilişkileri ve ipuçları.
- Journey hedefleri ve oturum kontrol noktaları; Endless yük geliş eşiği ve
  gönderilen yük/gemi miktarına dayanan zorluk yapılandırması.

## Açık şema ve doğrulama kararları

Hücre işgali/yerleşim gösterimi, kat desteği, yükleme noktası kimlik sırası,
kimliklerin bölüm genelindeki ad alanı, gizli/görünür özellik ayrımı, kelime/özellik
değer biçimleri, depo kapasite birimi, dönüşüm tarif/köken şeması ve kayıt sürümleme
henüz kesinleştirilmemiştir. Bu belge bunlar için örnek üretim JSON'u uydurmaz.
Model doğrulama, tam bölüm doğrulama ve çözülebilirlik kontrolü farklı aşamalardır.

Sonraki görevde yalnızca [açık kararlar](DECISIONS.md) içinden gerekenler çözülerek
bir sürümlü bölüm formatı ve gerçek validator kapsamı oluşturulmalıdır.
