# Sail & Solve — Kesinleşmiş oyun kuralları

GC-02 Revised güncel Sort Puzzle şartnamesidir. Manuel gemi yerleştirme yaklaşımı
iptal edilmiştir; [karar kaydı](DECISIONS.md) eski varsayımları replaced/superseded
olarak korur. Belgelenen tam motor davranışları GC-02'de uygulanmış sayılmaz.

## Yük seçimi ve otomatik kabul

- Oyuncu erişilebilir vagon yüküne dokunur; uygun gemiye otomatik taşıma temel etkileşimdir.
- Birden çok uygun gemide hedef önceliği henüz tanımlı değildir. Aday listesinin
  girdi sırası bir oyun önceliği değildir; GC-02 otomatik hedef seçmez.
- Oyuncu gemi içi hücre, koordinat, döndürme veya istifleme seçmez.
- Boyut tanımı kapasite tüketimini ve ağırlığı sağlar; bölümden gelir, rastgele üretilmez.
- Konteyner tüketimi pozitif ve tanımlı olmalıdır. Sabit üç boyut veya 1/2/3 kuralı yoktur.
- Kullanılan kapasite yüklü konteyner tüketimleri toplamıdır; kalan toplamdan kullanılanın çıkarılmasıdır.
- Yük boş kapasiteyi aşamaz; maksimum ağırlık ayrıca kontrol edilir. Tam sınıra ulaşma geçerlidir.
- Kapasite hedefi kullanılan birimlerin toplam kapasiteye eşit olmasıdır. Ağırlığın
  dolması tek başına yeterli değildir; kapasite hedefi de ayrılma kararı yerine geçmez.
- Gemi dolduğunda ve ilgili bütün koşullar sağlandığında otomatik ayrılır.
  Ayrılma/yerine gemi getirme GC-04'te uygulanacaktır.

## Gemi ve depo sınırları

- Üç sabit yükleme noktası; global en fazla üç aktif gemi.
- Gemi kuyruğu FIFO; sıradaki üç gemi görünür. Yerine sıradaki uygun gemi gelir.
- Eşzamanlı ayrılmaya uygun gemiler sabit yükleme noktası kimliği sırasıyla işlenir.
- Geçici depo LIFO'dur; bölümce belirlenen kapasiteden yükün tükettiği birimler düşülür.
- Erişilebilir yükler depoya yönlendirilebilir; uygun gemi yokken yönlendirmenin
  otomatik mi manuel mi olacağı açık karardır.
- Gemiden depoya dönüş sınırlı hakla mümkündür; bağlı konteynerler geri alınamaz.
- Vagondan vagona normal taşıma kapalıdır.

## Vagon ve başlangıç verisi

- Bir tren birden fazla vagon, bir vagon birden fazla yük taşıyabilir.
- Kaynak vagon kimliği korunabilir; görünürlük ve engelleyen yük kimlikleri ayrı veridir.
- Fiziksel engeller erişimi etkiler; yük kaldırılınca diğer yüklerin açılması mümkün olacaktır.
- Kesin erişim/gizli yük açılma algoritması ve geliş düzeni GC-03/açık karar kapsamındadır.
- Oyuncu vagonlara yük dizmez; başlangıç düzeni bölüm verisidir.
- Gizli özellikler başlangıçta belirlenir; sonradan rastgele üretilmez.
- Genel geometri vagon veya görsel düzen için kullanılabilir; gemi kabulü için zorunlu değildir.

## Hamle, geri alma ve kontrol noktaları

- Geçersiz hamle tur veya hamle hakkı tüketmez.
- Hamle sınırı bölüme göre değişebilir. Geri alma hakkı sınırlıdır.
- Gemi ayrılmasına neden olan hamle geri alınamaz.
- Geri alma bir hakkı tüketir ve önceki geçerli oyun durumunu geri getirir.
- Future Move iptali başarılıysa bir tur tüketir. Her ilerletilen bekleme turu,
  hamle sınırı olan bölümde bir hamle hakkı tüketir.
- Geri alma, kontrol noktası, bekleyen işlem, ayrılma ve sayaçların ayrıntılı
  işlem sırası henüz belirlenmemiştir; bu görevde varsayılan sıra kodlanmaz.

## Gemi kabulü ve eşleştirme

- Renk, kategori, kelime, özellik ve birleşik koşullar desteklenecektir.
- Bir geminin birden fazla kabul koşulu olabilir; AND/OR bağı bölüm verisinden gelir.
- Kelime ilişkileri anlamsaldır ve çevrimdışı, önceden hazırlanmış veriden değerlendirilir.
  Çevrimiçi yapay zekâ veya kelime eşleştirme API'si kullanılmaz.
- Bazı kabul koşulları ipuçlarıyla gösterilir. Gizli koşula uymayan yük reddedilir
  ve kısa ipucu sunulur.
- Renk eşleştirmesi ileride sembollerle de desteklenmelidir.

## Kazanma, kaybetme ve yardım

- Journey'nin temel kazanma hedefi bütün konteynerlerin gönderilmesidir; dönüşümde
  orijinal yüklerin tamamlanması köken bilgisi üzerinden takip edilir.
- Geçerli ilerleme yoksa kaybetme kontrolü yapılır. Önce tamamlanabilir bekleyen
  Future Move işlemleri değerlendirilir; yalnızca anlık taşıma yokluğu yeterli değildir.
- Kullanılabilir ve ilerleme sağlayabilecek yardım varsa oyuncuya kullanım seçeneği sunulur.
- Hiçbir geçerli yöntemle ilerleme mümkün değilse kaybetme gerçekleşir.
- Uygun hamleyi gösterme ve çözüme yönlendirme ayrı yardım türleridir.
- Ek geçici depo kapasitesi yardım olabilir; yalnızca mevcut bölüm/oturum için geçerlidir.
- Bütün temel bölümler ücretli yardım olmadan çözülebilir olmalıdır.
- Yayınlanan her bölüm çözülebilirlik kontrolünden geçer. Çözücü zaman aşımı,
  doğrudan çözülemezlik sonucu değildir.

Modlara özel kayıt ve oturum davranışı [GAME_DESIGN.md](GAME_DESIGN.md) belgesindedir.
