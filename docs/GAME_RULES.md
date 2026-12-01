# Sail & Solve — Kesinleşmiş oyun kuralları

GC-01 şartnamesidir. Aşağıdaki davranışlar temel veri modellerinden ayrı olarak
ilerleyen motor görevlerinde uygulanacaktır. Açık ayrıntılar [DECISIONS.md](DECISIONS.md)
belgesindedir; oradaki sorular bu kuralları değiştirmez.

## Yükleme ve gemiler

- Konteynerler vagonlardan sürükle-bırak ile alınır; gemiler temel yük hedefidir.
- Global aktif gemi sayısı üç; sabit gemi yükleme noktası sayısı üçtür.
- Gemi kuyruğu FIFO'dur ve sıradaki üç gemi görünür.
- Aynı anda ayrılmaya uygun gemiler, sabit yükleme noktası kimliği sırasıyla işlenir.
- Konteyner boyutları bölüme bağlıdır; ağırlıkları boyutlarına bağlıdır.
  Kesin eşleştirme tablosu henüz yoktur.
- Fiziksel yerleşim kare hücreli ızgaraya dayanır. Konteynerler farklı sayıda
  hücre kaplayabilir ve 90 derece döndürülebilir.
- Oyuncu gemideki konumu seçer. Gemi hem fiziksel alana hem maksimum ağırlığa sahiptir.
- Üst üste yükleme politikası gemiye göre değişebilir; kat desteği ayrıntıları açıktır.
- Gemi dolduğunda ve bütün ayrılma koşulları sağlandığında otomatik ayrılır.
  Fiziksel doluluğun kesin matematiksel tanımı henüz seçilmemiştir.
- Gemideki mevcut yüklerin yeniden düzenlenmesi kapalıdır.

## Erişilebilirlik, depo ve taşıma sınırları

- Vagonlarda erişilemeyen yükler olabilir; erişilebilirlik fiziksel engellenmeye bağlıdır.
- Gizli yük özellikleri bölüm başlangıç verisinde belirlenir; sonradan rastgele üretilmez.
- Geçici depo LIFO'dur; kapasitesi bölüme göre değişir.
- Vagondan vagona normal taşıma kapalıdır.
- Gemiden geçici depoya dönüş sınırlı hakla mümkündür; bağlı konteynerler geri alınamaz.
- Gemi erişimi, alan transferleri ve ilave kısıtlar etkin mekanik yapılandırmalarından gelir.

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
