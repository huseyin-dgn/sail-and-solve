# Sail & Solve — Karar kaydı

## Güncel karar — GC-02 Revised / Sort Puzzle

Dokunarak yük seçme ve otomatik yükleme geçerlidir. Manuel gemi konumu,
döndürme ve Tetris/serbest istifleme yaklaşımı **replaced/superseded** durumundadır.
Çelişki halinde bu bölüm GC-01 tarihsel kaydından önceliklidir; eski kayıt silinmemiştir.

### Eski varsayımların açık eşlemesi

GC-01 metninde aşağıdaki GD/TK/FY etiketleri ayrı başlık olarak bulunmuyordu.
Bu satırlar talepte belirtilen eski varsayımları ilgili metinlerle eşlemek içindir;
geçmişte bu kodların var olduğu iddia edilmez.

| Eski etiket / konu | Durum | Yerine geçen karar |
| --- | --- | --- |
| GD03 manuel gemi konumu | Replaced | Oyuncu yüke dokunur; yerleşim otomatik. |
| TK01 gemide oyuncu ızgarası | Superseded | Soyut kapasite birimleri; grid yalnızca yardımcı geometri. |
| TK02 oyuncu döndürmesi | Superseded | Yük kabulü yönelim girdisi istemez. |
| TK04 manuel çok katlı istif | Superseded | Görsel istifleme ileriki presentation/otomatik bileşen kararı. |
| FY03/FY04 manuel fiziksel istif varsayımları | Superseded | Gemiye birim ve ağırlık üzerinden otomatik kabul. |
| FY05 fiziksel doluluk | Replaced | Kullanılan birim = toplam birim kapasite hedefi; ayrılma ayrıca GC-04. |
| FY07 manuel döndürme davranışı | Superseded | Genel yönelim modeli korunur, oyuncu yükleme kontrolü değildir. |
| FY08 oyuncunun kullanılamayan gemi hücrelerini çözmesi | Superseded | Oyuncuya fiziksel hücre bulmacası sunulmaz. |
| OPEN-02 eski manuel kat desteği | Superseded | Görsel istifleme açık; Core yük kabulüne kat/hücre şartı konulmaz. |
| OPEN-03 eski manuel dağılım formülü | Replaced | Otomatik yüklemeye uygun Cargo Balance mekanizması yeniden kararlaştırılacak. |
| OPEN-04 eski doluluk tanımı | Replaced | Birim eşitliği tanımlandı; ağırlık doluluğu tek başına yeterli değil. |
| OPEN-11 depo kapasite birimi | Resolved | Depo da konteynerin veri odaklı kapasite birimlerini tüketir. |
| TECH-04 / TECH-05 / TECH-06 | Revised | Geometri yardımcıdır; CargoSize ağırlık/tüketim kaynağıdır; kelime/özellik ID'leri veri olarak eklenir. |

### Uygulanan teknik seçimler

Kapasite pozitif tamsayı kuantumlarıdır; üretim boyutları/değerleri sabitlenmez.
Ağırlık pozitif/sonlu bölüm verisidir, CargoSize'dan okunur. Aynı ID'li çelişen
boyutlar ilgili aggregate/aday havuzunda reddedilir. Gemi/depo toplamları girdiden
türetilir; geçersiz snapshot oluşturulamaz. Kabul sonuçları anlamlı nedenler
taşır. Koşulu olup checker'ı olmayan gemi `requiresMatching` döndürür.
Adayların giriş sırası hedef önceliği değildir; otomatik seçim yapılmaz.
Tek gemi snapshot yükleme, global kaynak/hedef taşıma komutu değildir.

### Güncel açık kararlar

1. Birden çok uygun gemide otomatik hedef önceliği.
2. Uygun gemi yokken depoya otomatik/manuel yönlendirme.
3. Vagon ve yeni yüklerin kesin geliş düzeni.
4. Vagon erişim ve gizli yük açılma kuralları/engel çözümü.
5. Boyutların kesin kapasite tüketim tablosu; 1/2/3 yalnızca örnektir.
6. Boyut-ağırlık tablosu, birim/sayısal hassasiyet ve gösterim eşikleri.
7. Otomatik yüklemeyle uyumlu Cargo Balance mekanizması; bölgesel formül seçilmedi.
8. Gemide görsel otomatik istifleme davranışı.
9. Bağlı yükleri farklı hedeflere gönderme etkileşimi.
10. Future Move ile otomatik hedef seçiminin ilişkisi; rezervasyon/hamle sınır durumları.

Undo/kontrol noktası sırası, dönüşüm tarif/köken şeması, Endless formülü,
eşleştirme/AND-OR veri şeması, nokta ID karşılaştırması/global ad alanı, oyun kaydı,
XP/puan/ekonomi/fiyatlar gibi çelişmeyen eski açık kararlar da açık kalır.
Consequence sınırsız bekletmenin LIFO depoyu/zorluğu etkisizleştirme riski korunur;
kurala aykırı yeni sınır eklenmez.

---


## GC-01 tarihsel kayıt — aşağıdaki revizyonla birlikte okunmalı

GC-01 talebindeki kurallar [GAME_RULES.md](GAME_RULES.md),
[GAME_MECHANICS.md](GAME_MECHANICS.md) ve [GAME_DESIGN.md](GAME_DESIGN.md)
belgelerine aktarılmıştır. Üç global aktif gemi, üç sabit yükleme noktası,
FIFO/görünür üçlü, LIFO, atomik grup/dönüşüm ve ücretli yardımsız temel
çözülebilirlik korunur; manuel gemi yerleşimi içeren kararlar aşağıdaki GC-02 revizyonuyla geçersiz kılınmıştır.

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

## GC-01 arşivi — önceki GC-02 hazırlık notu (superseded)

GC-01 temel veri modelleriyle ilerlenebilir; fakat sonraki davranışın dayandığı
açık kararlar çözülmeden ilgili algoritma tasarlanmamalıdır. Bu kayıt GC-02'yi
başlatma veya bütün açık konuların karara bağlandığı anlamına gelmez.
