# Sail & Solve — Oyun tasarımı

## GC-15 ? Playable Journey campaign

Journey now starts from the approved map and port cards, opens real level cards,
and runs the existing central GameEngine through HarborSession. The technical
catalog has **two development ports, two groups and eight levels**. These are
verification content, not a production port count, release catalog or difficulty
curve. The first level is open; each current-version genuine win opens the next.
Completed current-version levels remain replayable and retain their best winning
move/time results. Losses are recorded without opening the next level.

The player can pause/resume, use authorized undo/checkpoint, restart with a new
session, return to settings or confirm leaving an unfinished game. Terminal UI
shows actual manifest/root progress, moves, measured time when configured, save
status and next-level availability. Failed saves offer retry; the next level stays
locked until the write succeeds. Leaving with an unsaved result warns explicitly.
No unfinished game snapshot is persisted. Existing artwork and cream/gold screens
are reused. See TEST_STRATEGY.md for acceptance and DECISIONS.md for open policies.

## GC-14 - Cargo Transformation

Merge, Split and Convert now run instantly at a level-authored transformation
station. A bounded visible output bay holds real output cargo. Ingredient selection
is read-only: containers remain at their source until confirmation. Recipes,
station capacity units, output capacity units, station rights, sources, area access,
move/turn costs, group behavior, immediate output transport and undo policy are
explicit level data. There are no production recipe, capacity or economy defaults.

Transformation may change physical cargo count, size, weight and properties.
Journey progress counts fulfilled initial obligations: every surviving descendant
of each initial cargo must reach a departed manifest. One split descendant is
insufficient; a merged result can complete multiple roots. The UI uses completed
initial obligations, while Core also reports live physical and shipped counts.

Existing approved UI/artwork, manual-free ship loading and the global three-dock
fleet are preserved. Earlier milestone sections below describe their original scope.

## GC-13B.2 - Cargo Balance playable integration

Cargo Balance remains an opt-in level mechanic. Players select cargo and send it
to a ship; the engine assigns logical regions automatically. There are no manual
slots, rotations, or rearrangement controls. Container selection order can change
balance even for identical final manifests. Capacity, total weight, matching,
area reachability, and balance are separate constraints.

A full unbalanced ship stays docked. Valid independent cargo retrieval offers
recovery through the existing LIFO depot and consumes the existing allowance.
Balance summaries, optional manifest details, and gentle visual hull tilt explain
this state without adding a second game model. Disabled levels show no new weight
or balance controls. All approved PRO-03 sprites and other screens are preserved.

Production tolerances, loading order, and admission of intermediate imbalance
remain open; development fixture values do not settle those product policies.

## GC-12 — Linked Cargo ve atomik grup transferi

Bağlı yük, iki veya üç konteynerin tek oyuncu eylemiyle taşınmasıdır. Bir üyeyi seçmek tüm grubu seçer. Üyeler farklı gemilere dağıtılabilir; her üyenin fiziksel erişimi ve bütün dağılımın kabulü gerekir. GC-12 ayrı geliştirme örneğidir; Journey/Endless üretim içeriği değildir.

## GC-11 — Consequence (uygulanan kapsam)

İki bağlı yük alanı tek merkezi durum, mevcut tren/vagonlar ve global üç sabit
yükleme noktası üzerinden çalışır. Alanlar gemi noktası ve ortak/ayrı LIFO depo
bağlantılarını referanslar. Tek/çift yön, doğrudan gemiye geçiş veya sınırsız
transfer noktasında bekletme bölüm verisidir; üretim maliyeti/hak sınırı atanmaz.
Sınırsız bekletmenin LIFO depoyu ve zorluğu etkisizleştirme riski korunur; bunu
sınırlayan gizli kapasite, ücret veya süre eklenmedi. Yeni GC-11 notları aşağıdaki
aşama geçmişinin “henüz yok” ifadelerinden daha günceldir.

## GC-10 — Uygulanan kapsam

Normal ve gecikmeli yükler birlikte çalışır. Bekleyen yük özgün kaynağında kalır,
engellemeye devam eder ve hedef gemide kapasite/ağırlık rezerve eder. Rezervasyon
manifest veya gönderilmiş yük değildir. Üretim gecikme/hak değerleri atanmadı.
[Açık kararlar ve teknik sözleşme](DECISIONS.md) korunur. Önceki aşamalardaki
Future Move “henüz yok” ifadeleri aşağıda tarihsel kayıt olarak durur.

## PRO-02 — Yoğun arena ve yeni temel etkileşim

Onaylanan yön tek, düzensiz ve çok katmanlı bir konteyner arenasıdır. Ayrı vagon
kartları kullanılmaz; tren/vagonlar yüklerin gerçek mantıksal kaynakları olarak
korunur. Üç sabit gemi üstte, LIFO depo altta, yakınlaştırılıp kaydırılabilen arena
ortadadır. Normal oynanış bir web sayfası gibi aşağı kaydırılmaz.

Birincil hareket: yükü kısa süre basılı tutup uygun gemiye sürükle. Dokunarak
otomatik/seçimli hedefleme ve erişilebilir yük listesi alternatif olarak kalır.
Gemi içindeki yerleşim otomatik; manuel slot, döndürme veya Tetris yoktur.
Aynı vagonda çoklu doğrudan engelleyiciler artık Core tarafından desteklenir.
Vagonlar arası fiziksel engelleme kararı açık kalır; kaynak sahipliği değişmez.

12/24/36 yüklü üç geliştirme örneği farklı zincir/dallanma ve katmanlar gösterir;
bunlar üretim limitleri değildir. Oyuncak görünümlü ayrı çizimler gelecekte sprite
ile değiştirilebilir; nihai grafik, yardım/ödül veya GC-10 mekaniği eklenmedi.
PRO-01'in 32 yükü içeren bölümü ve eski ekranı korunur.

## GC-09 — Uygulanan sonuç değerlendirmesi

Journey yalnız başlangıç envanterindeki bütün yükler ayrılmış gemi manifestlerinde
bulunup yapılandırılmış ek hedefler doğrulandığında kazanılır. Aktif gemideki yük
ayrı metrik olup gönderilmiş sayılmaz. Son geminin eksik dolulukla tamamlanması,
boş başlangıç hedefi ve Endless bitiş politikaları belirsiz bırakılır.

Normal yasal hamle, kullanılabilir kurtarma, belirsiz değerlendirme ve kesin
kazanma/kaybetme ayrı sonuçlardır. Tamamlanmış oturum yeniden aktif olmaz;
ödül/XP/yıldız, kalıcı ilerleme, zaman ölçümü veya sonuç ekranı eklenmedi.
İlk prototip GameEngine.execute, GameQueries.selectCargo/locate/snapshot/outcome
ve legalMoves API'lerini kullanabilir. UI/görsel çalışma bu kapsamda yapılmadı.

## GC-08 ve önceki aşamaların tarihsel kaydı

## GC-08 — Uygulanan kapsam

Merkezi undo, yapılandırılmış haklar ve dört taşıma yolunun snapshot restorasyonu
uygulandı. Hamle/tur geri yüklenir; sürüm ileri gider. Gemi ayrılması önceki
geçmişi kapatır, ayrılmış gemi/manifest/FIFO geri getirilemez. Üretim hak sayısı
atanmadı; bölüm undoLimit sağlar, verilmezse hak verilmez (0).

Journey checkpoint temeli varsayılan kapalıdır; açık sonlu politika ve doğrulama
gerekir. Sıklık, manuel/otomatik üretim, nihai hak ekonomisi ve süre/hamle ilişkisi
açık ürün kararlarıdır. Kalıcı kayıt/ilerleme eklenmedi. V1–V3 UI ve görseller
korundu; çoklu bloker ihtiyacı sonraki kapsamda kalır.

Durum: GC-07. Sail & Solve, otomatik yüklemeli stratejik bir **Sort Puzzle**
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
GC-06 veri odaklı eşleştirme motoru uygulanmıştır: fiziksel kapasite adayı tam
geçerli hedef değildir. Eşleştirme eksikse sonuç tamamlanmamıştır; otomatik hedef veya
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
Hedef aşımı politikası açık kalır. GC-06 eşleştirmesi aşağıda uygulanmıştır;
GC-07 merkezi oturum, komut ve tur yönetimi aşağıda uygulanmıştır.

## GC-06 eşleştirme — uygulandı

M01 renk, M02 kategori, M03 çevrimdışı anlamsal kavram, M04 özellik/boyut/ağırlık
ve M05 AND/OR kuralları bölüm verisinden gelir. Üretim renk/kategori/sözlük listesi
sabitlenmez. Anlamsal ilişkiler yalnız açık yönlü kayıtlardır; simetri, geçişlilik
ve kendine ilişki varsayılmaz. Türkçe/İngilizce gösterimler aynı kavram ID'sini
kullanır; dil eşleşme sonucunu değiştirmez. Ağ, LLM veya embedding kullanılmaz.

Bir geminin birden çok koşul referansı varsa AND/OR ilişkisi açıkça verilmelidir.
İç içe koşullar desteklenir; boş ifade veya eksik yapılandırma kabul üretmez.
Gizli koşullar her zaman değerlendirilir. Oyuncu görünümü yalnız açık kuralları
ve izinli ipucu kimliklerini taşır; gizli ifadeleri ve dahili tanıları içermez.

`CargoMatchingEngine.check` mevcut hedef/taşıma kabul sözleşmesine bağlanır.
Atomik taşıma, kapasite ve ağırlık güvenliği, depo onayı/LIFO, FIFO ve geri taşıma
hakları korunur. Matching; bağlı grup, Cargo Balance veya rezervasyon izni değildir.

## GC-07 merkezi oturum — uygulandı

`GameState`, mevcut `CargoTransferState` nesnesini doğrudan içerir. Tren, vagon,
gemi, kuyruk, depo, cargo konumu ve geri taşıma hakları ikinci kayıtta tutulmaz.
`GameConfiguration` bölüm/oturum kimliği, mod, başlangıç, matching kataloğu ve
isteğe bağlı pozitif hamle sınırını doğrular. `GameEngine` tek oturum geçiş noktasıdır.

Başlangıç ready ve sıfır tabanlı tur/hamle/sürüm 0'dır; açık başlatma active yapar.
Her başarılı taşıma (gemiden depoya geri taşıma dahil) bir hamle ve bir tur tüketir.
Geri taşıma ayrıca kendi hakkını tüketir. Otomatik vagon/gemi akışları ayrı hamle
değildir ve tekrar çalıştırılmaz. Sorgu, hedef seçimi veya depo onayı beklemek ve
geçersiz işlem sayaç değiştirmez. Hamle sınırı olmayan oyun desteklenir; tükenme
yeni taşımayı engeller, kazanma/kaybetme kararı oluşturmaz.

Başlatma/duraklatma/devam yalnız yaşam durumunu ve sürümü değiştirir. Paused
durumunda sorgular kullanılabilir, taşıma yürütülemez. Her başarılı durum değişimi
sürümü artırır; oturum ve isteğe bağlı beklenen sürüm kontrolü eski komutları reddeder.
Oyuncu sorguları gizli gemi kuralı taşımayan görünümler sunar. Domain sonuçları
manifestleri/undo engelini korur; tam undo GC-08, nihai sonuçlar GC-09 kapsamındadır.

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

Gelecek görsel yön: renkli ve profesyonel 2.5D casual arayüz, geniş liman arenası,
üç noktaya sürekli gemi gelişi/ayrılması, düzensiz ve farklı boyutlarda çok katlı
konteyner düzenleri. Bazı bölümlerde yaklaşık beş katlı örnek yığınlar düşünülebilir;
beş kat zorunlu veya maksimum değildir. Daha küçük, yat benzeri stilize yük gemileri
değerlendirilebilir. Otomatik yükleme, tren/vagon sistemi ve giriş/menü tasarım tarzı
korunur. Bunlar gelecekteki grafik hedefidir; yeni fiziksel kural veya GC-06 grafik işi değildir.

GC-07 yeni düşük cargo adedi/kat sınırı eklemez; örnekler üretim arena boyutunu
sınırlamaz. Yoğun ve karmaşık düzenler için çoklu doğrudan engelleyici desteği
PRO-02 ile aynı vagon içinde uygulanmıştır; vagonlar arası fiziksel engelleme açık kalır.
Grafik, Flame, Blender ve görsel olarak oynanabilir sahne bu aşamada üretilmedi.

İlgili belgeler: [kurallar](GAME_RULES.md), [mekanikler](GAME_MECHANICS.md),
[açık kararlar](DECISIONS.md), [yol haritası](DEVELOPMENT_ROADMAP.md).
