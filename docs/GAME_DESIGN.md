# Sail & Solve — Oyun tasarımı

Durum: GC-05. Sail & Solve, otomatik yüklemeli stratejik bir **Sort Puzzle**
oyunudur. Önceki manuel gemi yerleşimi/Tetris yorumu replaced durumundadır;
geçmişi [DECISIONS.md](DECISIONS.md) belgesinde korunur.

## Kesinleşmiş temel oynanış

1. Yüklü tren ve vagonlar limana gelir; başlangıç yükleri bölüm verisinden sağlanır.
2. Oyuncu erişilebilir bir konteynere dokunur. Görünürlük ve erişilebilirlik aynı şey değildir.
3. Uygun aktif gemi adayları kapasite, ağırlık ve ilgili kabul koşullarıyla değerlendirilir.
4. Hedef belirlenebildiğinde yük otomatik taşınır; gemi içi görsel yerleşim otomatik yönetilir.
5. Kapasite hedefi ve bütün ilgili ayrılma koşulları sağlandığında gemi ayrılır,
   FIFO kuyruğun başındaki gemi gelir; sıra özelliklere göre değiştirilmez.
6. Oyuncu diğer yükleri yönetir; bölüm hedefleri sağlandığında bölüm tamamlanır.

GS01–GS03 onaylanmıştır: tek uygun gemi otomatik hedef olur; birden fazla uygun
gemide oyuncu seçim yapar. Uygun olmayan gemi geçerli hedef olarak sunulmaz.
Uygun gemi yoksa oyuncuya depo seçeneği sunulur; otomatik depoya taşıma yoktur.
Uygun gemi varken normal vagon-depo gönderimi yasaktır. GC-04 hedef sonuçları,
GC-05 depo uygunluğu ve atomik kaynak/hedef taşıması uygulanmıştır.
GC-06 tam eşleştirme motoru henüz yoktur: fiziksel kapasite adayı tam geçerli
hedef değildir. Eşleştirme eksikse sonuç tamamlanmamıştır; otomatik hedef veya
kesin depo yönlendirmesi üretilmez.

Oyuncu gemi hücresi, X/Y/Z konumu veya yönelim seçmez; döndürme, serbest dizme,
manuel istifleme ve fiziksel çakışma çözümü temel bulmaca etkileşimi değildir.
Izgara/koordinat/yönelim yardımcı geometri olarak korunabilir; kapasite kuralı
veya oyuncu kontrolü değildir. GC-02 yeni görsel/animasyon üretmez.

Konteyner boyutu bölümce tanımlanan kapasite tüketimi ve ağırlığı sağlar.
Üretim verisi sabit küçük/orta/büyük üçlüsüne veya 1/2/3 değerlerine bağlı değildir.
Gemide kapasite birimleri ve maksimum ağırlık ayrı sınırlar olarak kontrol edilir.
Ağırlık sınırına ulaşmak tek başına ayrılma nedeni değildir.

Üç sabit yükleme noktası, global **en fazla üç aktif gemi**, FIFO kuyruk ve
görünür sıradaki üç gemi korunur; Consequence bunları alan başına çoğaltmaz.
Geçici depo LIFO ve bölümce belirlenen kapasite birimleriyle çalışır.
Vagon erişimi, depo, kuyruk ve özgün mekanikler stratejik bulmacayı oluşturur.
Bütün temel bölümler ücretli yardım olmadan çözülebilir olmalıdır.

## GC-04 gemi yönetimi — uygulandı

Üç yükleme noktası boş veya tek gemilidir; nokta kimliği gemi değişiminde korunur.
Kuyrukta/aktif/ayrılmış durumları değişmez filo üyeliğinden türetilir. Ayrılmış
gemi normal akışta yeniden kullanılamaz. Kimlikler bütün yaşam döngüsünde doğrulanır.

Pozitif doluluk hedefi bölüm/gemi verisinden gelir ve toplam kapasiteyi aşamaz;
verilmezse toplam kapasitedir. Hazır olma boş olmayan gemide kullanılan birimin
hedefe tam eşitliğini ve etkin ek koşulların doğrulanmasını gerektirir. Hedefi
aşan fakat toplamı aşmayan yükün kabul politikası açık kalır; motor bu durumda
belirsiz politika sonucu verir. Cargo Balance formülü üretilmez.

Tam doğrulanmış tek hedef otomatik, çok hedef oyuncu seçimi sonucudur. Hedefler
sabit nokta kimliği sırasındadır; ilk/dolu/büyük gemi önceliği yoktur. Seçilmiş
gemi yükleme öncesi güncel filo üzerinde yeniden doğrulanır.

Ayrılma hazır gemiler üzerinde açık bir domain akış adımıyla değerlendirilir.
Aynı işlem başındaki hazır gemiler nokta kimliğinin `String.compareTo` sırasıyla
işlenir; FIFO başı boşalan aynı noktaya mantıksal olarak hemen gelir. Yeni gelen
gemi aynı çağrıda yeniden ayrılmaz. Sonraki üç gemi gizli kabul koşulu ve yük
özellikleri içermeyen önizleme olarak okunur; sorgu kuyruğu tüketmez.

Kuyruk biterse noktalar boş kalabilir; bu kazanma veya kaybetme değildir. Ayrılan
gemilerin yük manifestleri korunur, yeni gemiye aktarılmaz. İşlemler eski snapshot'ı
değiştirmez. GC-05 bu davranışları atomik taşımaya bağlar; oynanabilir Flutter
sahnesi henüz yoktur.

## GC-05 atomik taşıma — uygulandı

Vagondan gemiye, vagondan depoya, depodan gemiye ve gemiden depoya sınırlı geri
taşıma desteklenir. `CargoTransferState` tren/filo/depo ve bölümden gelen geri
taşıma hakkını birleştirir; konum ayrı değiştirilebilir kayıtta tutulmaz.
Henüz gelmemiş vagonlar ve ayrılmış manifestler dahil bütün cargo kimlikleri
benzersizdir. Her başarılı taşıma kimlik kümesini ve cargo nesnesini korur;
başarısız komut aynı snapshot'ı döndürür.

Normal depo seçeneği yalnız kesin olarak geçerli gemi yoksa ve kapasite yeterliyse
sunulur; açık oyuncu onayı olmadan taşıma gerçekleşmez. Depo LIFO'dur; yalnız son
yük çıkarılır. Yeni gemi geldiğinde otomatik depo boşaltımı yapılmaz. Gemiden
depoya geri taşıma ayrı bir işlem olup GS03 normal yönlendirme yasağına tabi değildir;
başarıda bir hak tüketir, genel undo değildir ve ayrılmış gemiyi geri çağırmaz.

Bağlı grup üyeliği güvenilir `CargoGroupCheck` sözleşmesiyle doğrulanır. Eksik veya
unknown bilgi geçerli sayılmaz; bilinen bağlı yük tekli komutla taşınmaz. GC-12
grup motoru, Future Move/kilit/rezervasyon ve Cargo Balance uygulanmadı.
Hedef aşımı politikası açık kalır. Tam GC-06 eşleştirmesi ve GC-07 tur motoru yoktur.

## Vagon stratejisi — VG01–VG06

Bir bölümde birden çok tren olabilir; her trenin vagon sırası bağımsızdır.
Bölüm bütün vagonları başlangıçta aktive edebilir veya yapılandırılmış sayıda
aktif vagonla sıralı akış kullanabilir. Boşalan vagonun yerine yalnızca o trenin
önceden tanımlı sıradaki vagonu gelir; yeni vagon üretilmez.

Başlangıçta yükler yan yana veya üst üste düzenlenebilir; oyuncu yeniden dizmez.
Renk/kategori/eşleştirme özellikleri engellenmişken de görünürdür. Aktif olmayan
vagondaki yük seçilemez. Doğrudan engelleyici kaldırıldığında ilgili yük açılır;
ilişkisiz yüklerin veya bütün zincirin kaldırılması gerekmez. Engelli yüke dokunma
taşıma başlatmaz, veriyi değiştirmez ve tur/hamle tüketmez; engel kimliği sunulur.
Çoklu doğrudan engelleyici üretim politikası açıktır; GC-03 güvenli temel olarak
yük başına en fazla bir doğrudan engelleyici kabul eder.

## Modlar

**Journey:** sıralı bölüm ilerlemesi; temel hedef bütün orijinal konteynerlerin
  gönderilmesidir. Dönüşmüş çıktılar için orijinal yük kökeni dikkate alınır.
  Bölüme bağlı süre sınırı ve özel başarı hedefleri desteklenecektir. Tamamlanan
  bölümler tekrar oynanabilir. Kalıcı ilerleme bölüm sonunda kaydedilir.
  Kontrol noktaları sadece mevcut aktif oturuma aittir; kaybedilen bölüm baştan
  veya uygun oturum içi kontrol noktasından sürdürülebilir.

**Endless:** mevcut yükler azaldıkça yeni yükler gelir. Tetikleme eşiği kalan
  konteyner sayısı veya toplam yük hacmi olabilir. Zorluk gönderilen yük veya
  gemi miktarına göre artar; formülü henüz belirlenmemiştir. Duraklatma serbesttir.
  Oturum kaydedilip sürdürülebilir. İlerleme mümkün değilse veya tanımlanmış diğer
  başarısızlık koşulları oluşursa oyun sona erer. İleride gerçek zamanlı davranış
  FPS'den bağımsız ve deterministik olacaktır.

Zorluk adları: kolay, orta, zor, uzman. Bu adlara henüz sayısal eşik atanmaz.
Elle tasarlanmış ve doğrulanmış otomatik üretilmiş bölümler desteklenecektir.

## Gelecek ürün kapsamı; GC-02 Revised içinde uygulanmaz

XP/seviye, başarımlar, Journey/Endless liderlik tabloları, yerel çevrimdışı
skorlar, ileride çevrimiçi sıralama, tek oyun içi para birimi, reklamlar,
ücretli özellikler ve uygulama içi satın alma, gerçek hesaplar, profesyonel
grafikler, ses ve titreşim motorları ürün kapsamındadır. Değerleri, fiyatları
ve işleyişleri bu görevde belirlenmez. Hikâye ve açık dünya yalnızca gelecekte
değerlendirilecek fikirlerdir.

## Grafik ve uygulama sınırı

Mevcut UI-01–UI-17 uygulama ekranları, profil, ayarlar, oturum, yerel depolama
ve Türkçe/İngilizce desteği korunur. Mevcut illüstrasyon ve ikonlar geçicidir.
Profesyonel liman, gemi, tren, konteyner, vinç, logo ve karakter grafikleri ART
aşamasına aittir. GC-02 Revised yeni grafik veya oynanabilir sahne üretmez.

İlgili belgeler: [kurallar](GAME_RULES.md), [mekanikler](GAME_MECHANICS.md),
[açık kararlar](DECISIONS.md), [yol haritası](DEVELOPMENT_ROADMAP.md).
