# Sail & Solve — Karar kaydı

## Kesinleşmiş ürün kararları

GC-01 talebindeki kurallar [GAME_RULES.md](GAME_RULES.md),
[GAME_MECHANICS.md](GAME_MECHANICS.md) ve [GAME_DESIGN.md](GAME_DESIGN.md)
belgelerine aktarılmıştır. Üç global aktif gemi, üç sabit yükleme noktası,
FIFO/görünür üçlü, LIFO, atomik grup/dönüşüm ve ücretli yardımsız temel
çözülebilirlik bu kayıtta yeniden tartışmaya açılmaz.

## GC-01 teknik seçimleri — uygulanmış, geri alınabilir

| Kimlik | Seçim | Gerekçe / sınır |
| --- | --- | --- |
| TECH-01 | Saf Dart; yeni runtime bağımlılığı yok. | Platform ve sunumdan bağımsız temel. |
| TECH-02 | `final` modeller, snapshot listeleri ve runtime constructor doğrulaması. | Dış listenin mutasyonu modeli değiştiremez; kontroller assert ayarına bağlı değildir. |
| TECH-03 | Opak metin `EntityId`; boş/kenar boşluklu/ASCII kontrol karakterli kimlik reddi. | Üretilen kimlik, biçim normalizasyonu veya rastgelelik yok; metin aynen korunur. |
| TECH-04 | Yerel ızgarada sıfır tabanlı sütun/sağ, satır/aşağı; saat yönünde dört yönelim. | Ekran koordinatı ve izometrik çizimden bağımsız veri temsilidir. Fiziksel yerleşim uygulanmaz. |
| TECH-05 | Boyutlar pozitif tamsayı sınırlar; pozitif sonlu sayısal ağırlık/kapasite. | Değer doğrulamasıdır, ağırlık tablosu veya doluluk/denge hesabı değildir. |
| TECH-06 | Konteyner temel özellikleri isteğe bağlı renk/kategori kimliğiyle sınırlı. | Her yükte hangi özelliklerin zorunlu olduğu varsayılmaz; yokluk eşleşme değildir. Diğer eşleştirme türleri için erken şema uydurulmaz. |
| TECH-07 | Tren/vagon ve depo listeleri girdi sırasını korur; yinelenen üye kimlikleri reddedilir. | Aynı trende yük iki vagonun sahibi olamaz. Bölüm genelindeki registry henüz yoktur. |
| TECH-08 | Depo snapshot sırası alttan üste. | Son üye üst yükü temsil eder; push/pop veya taşıma davranışı yoktur. |

Bu teknik seçimler kesinleşmemiş ürün davranışlarını karara bağlamaz.
Örneğin `GridSize` alanı bütün hücrelerin işgal edildiğini veya geminin dolu
olduğunu göstermez; `Ship` constructor'ı bir geminin ayrılmaya hazır olduğunu doğrulamaz.

## Açık ürün ve uygulama kararları — uygulanmayacak

| Kimlik | Bekleyen karar | Etkileyeceği alan |
| --- | --- | --- |
| OPEN-01 | Boyut-ağırlık tablosu, ağırlık birimi/sayısal hassasiyet ve hafif/orta/ağır eşikleri. | Bölüm doğrulama, Cargo Balance ve gösterim. |
| OPEN-02 | Çok katlı gemilerde yük desteği, kat/üst üste yerleşim kuralları. | Fiziksel yerleşim ve gemiye özgü politika. |
| OPEN-03 | Kesin ön/arka ve sağ/sol denge formülü. | Denge kabulü ve ayrılma. |
| OPEN-04 | Fiziksel doluluğun kesin matematiksel tanımı. | Otomatik ayrılma; yalnızca ağırlık/alan toplamından türetilmez. |
| OPEN-05 | Future Move ve hamle sınırının bütün sınır durumları; eşzamanlı tamamlanma bağı. | Son hakta bekleme/iptal/tamamlama, deterministik zamanlayıcı. |
| OPEN-06 | Undo ve kontrol noktalarında ayrıntılı işlem sırası. | Sayaçlar, rezervasyon, kaynak kilidi, ayrılma ve geçmiş. |
| OPEN-07 | Bağlı yüklerin farklı hedeflerini seçme etkileşimi ve komut sözleşmesi. | Sunum ile atomik motor işlemi arasındaki sınır. |
| OPEN-08 | Dönüşüm tariflerinin kesin şeması ve orijinal kökenin paylaşımı. | Çoğaltma/kayıp önleme, orijinal tamamlanma takibi ve grup bütünlüğü. |
| OPEN-09 | Endless zorluk artış formülü ve bölüm/oturumdaki kesin eşikler. | Yeni yük, zorluk ve zaman davranışı. |
| OPEN-10 | XP, puanlama, ekonomi değerleri ve ücretli ürün/fiyatlandırma. | Sonraki ürün görevleri; GC-01'de değer atanmaz. |
| OPEN-11 | Depo kapasitesinin birimi ve değişken boyutlu yüklerce tüketimi. | Depo sığma kontrolü; GC-01'de adet/alan/hacim seçilmez. |
| OPEN-12 | Gerçek hücre işgali, yük konumları/engeller ve fiziksel erişilebilirlik şeması. | Yerleşim ve erişim doğrulaması; şu an yalnızca boyut/koordinat değerleri vardır. |
| OPEN-13 | Yükleme noktası ID biçimi ve sırasının karşılaştırma tanımı; bölüm genelinde ID ad alanı. | Kesinleşmiş ID sıralı ayrılmayı deterministik uygulama. |
| OPEN-14 | Kelime/özellik koşullarının ve AND/OR ifadelerinin veri şeması; çevrimdışı ilişki kataloğu. | Eşleştirme, gizli koşul ve ipuçları. |
| OPEN-15 | Gelecek oyun kayıt/oturum formatı, kontrol noktası uygunluğu ve sürümleme. | Journey bölüm sonu kaydı ve Endless sürdürme. |

## Kaydedilen risk

Consequence transfer noktası sınırsızdır ve bölüm politikasına göre sınırsız
bekletebilir. Bu durum geçici depoyu/zorluğu etkisizleştirebilir. Kesinleşmiş
kurala aykırı bir sınır eklenmedi; sonraki bölüm tasarımı ve doğrulama kapsamına
taşındı. Ayrıca çözücü zaman aşımı, çözülemezlik kanıtı olarak kullanılmayacaktır.

## GC-02 ön koşulu

GC-01 temel veri modelleriyle ilerlenebilir; fakat sonraki davranışın dayandığı
açık kararlar çözülmeden ilgili algoritma tasarlanmamalıdır. Bu kayıt GC-02'yi
başlatma veya bütün açık konuların karara bağlandığı anlamına gelmez.
