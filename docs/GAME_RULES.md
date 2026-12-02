# Sail & Solve — Kesinleşmiş oyun kuralları

GC-03 güncel Sort Puzzle şartnamesidir. Manuel gemi yerleştirme yaklaşımı
iptal edilmiştir; [karar kaydı](DECISIONS.md) eski varsayımları replaced/superseded
olarak korur. Tasarım onayı, tam motor davranışının uygulanması anlamına gelmez.

## Yük seçimi ve otomatik kabul

- Oyuncu erişilebilir vagon yüküne dokunur; uygun gemiye otomatik taşıma temel etkileşimdir.
- GS01: Tek uygun gemi otomatik hedef; birden fazla uygun gemide oyuncu seçer.
  Uygun olmayan gemi geçerli hedef olarak sunulmaz. Sabit bir öncelik veya
  dolmaya en yakın gemiyi kendiliğinden seçme kuralı yoktur.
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
- GS02: Uygun gemi yokken oyuncuya depo seçeneği sunulur; yük kendiliğinden depoya gitmez.
- GS03: Uygun gemi varsa depoya gönderme yasaktır.
- DP01: Depodan yalnızca son eklenen uygun yük, oyuncunun dokunmasıyla gönderilebilir.
  Yeni gemi geldiğinde yükler otomatik çıkmaz; diğer depo yüklerine doğrudan erişilemez.
- DP02: Uygun gemi yok ve depo doluysa taşıma reddedilir. Tek ret doğrudan kaybetme
  değildir; diğer ilerleme yolları/Future Move/yardımlar sonraki motorda değerlendirilir.
- DP03: Journey gemi sırası önceden belirlenir; Endless gemi sırası deterministik üretilir.
- DP04: Ayrılma sonrası yeni gemi mantıksal olarak hemen gelir; animasyon Core dışındadır.
- Gemiden depoya dönüş sınırlı hakla mümkündür; bağlı konteynerler geri alınamaz.
- Vagondan vagona normal taşıma kapalıdır.

GS01–GS03 ve DP01–DP04 burada onaylı tasarımdır; GC-03 gemi/depo yürütme
motoru, FIFO veya global taşıma komutu eklemez.

## Vagon ve başlangıç verisi

- VG01: Birden fazla tren ve değişken sayıda vagon/yük desteklenir. Trenlerin sırası ve akışı bağımsızdır.
- VG02: Bütün vagonlar başlangıçta aktif veya yapılandırılmış aktif sınırla sıralı
  akış olabilir. Boşalan aktif vagon ayrılır; o trenin sıradaki tanımlı vagonu aktive edilir.
- VG03: Başlangıç düzeni yan yana/üst üste olabilir; bölüm verisinden gelir.
- VG04: Engellenen yükün renk/kategori/eşleştirme bilgisi görünürdür. Engel gizlilik değildir.
- VG05: Yalnızca mevcut doğrudan engelleyici dikkate alınır. A→B→C zincirinde A
  kaldırılınca B açılır; C, B kaldırılana kadar engellidir. İlişkisiz yükler etkilenmez.
- VG06: Engelli dokunuş taşımayı başlatmaz, kaynak/tur/hamleyi değiştirmez; doğrudan engel ID'si döner.
- Aktif olmayan vagon seçilebilir kaynak değildir. Kaynak tren/vagon ve sıra,
  tek yetkili iç içe sahiplik verisinden türetilir; çelişen kaynak metadatası reddedilir.
- Kendine referans, döngü, yinelenen/eksik veya vagon dışı engel referansı reddedilir.
- Çoklu doğrudan engelleyici üretim politikası açık; GC-03 yük başına en fazla birini destekler.
- Oyuncu vagonlara yük dizmez; başlangıç düzeni bölüm verisidir.
- Temel vagon yükleri otomatik gizlenmez; özel gizlilik davranışı eklenmez.
  Gemilerin gizli kabul koşulları/ipuçları ayrı sistemdir. Gelecekteki özel
  özellikler başlangıç verisinde belirlenir; sonradan rastgele üretilmez.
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
