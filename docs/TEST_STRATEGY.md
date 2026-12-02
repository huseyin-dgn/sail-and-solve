# Sail & Solve — Test stratejisi

## GC-05 kapsamı

`cargo_transfers_test.dart` public API üzerinden 26 davranış testi ekler;
GC-01–GC-04'ün 70 testi korunarak toplam 96 Game Core testi geçti. Kök
`dart analyze --fatal-infos` temiz; hedefli 1 mobil paket bağlantı testi geçti.

- Vagon/vagon, vagon/gemi, depo/gemi ve ayrılmış/yeni aktif cargo çakışmaları;
  gelmemiş vagon/önceden yüklü kuyruk kimlikleri, global boyut tutarlılığı.
- Nesnesiz kaldırma makbuzunun ve çelişen tarihsel kaynağın reddi; gerçek konumun
  aktif/gelmemiş vagon, depo, aktif/kuyruk/ayrılmış gemi üyeliğinden türetilmesi.
- Dört taşıma yolu ve başarı başına aynı cargo nesnesi/sabit kimlik kümesi;
  dört yolu ardışık kullanan makbuz-LIFO-geri alma-gönderim senaryosu.
- Tekli otomatik/çoklu seçim, açık normal depo onayı, uygun gemi varken depo yasağı,
  eksik/deferred matching ile gemi veya depo hedefi oluşturmama.
- Kaynak doğru/hedef yanlış, hedef uygun/kaynak engelli veya gelmemiş; blocker
  bilgisinin korunması, stale kaynak ve artık dolmuş/aktif olmayan hedefin yeniden kontrolü.
- Farklı boyutlarla depo birim tüketimi, tam sınır/aşım, ağırlık sınırı eklememe;
  yerel push/pop, boş depo, yanlış cargo ve LIFO sırası/immutability.
- Geri taşıma başarısında bir hak tüketimi; hak yok, depo dolu, yanlış sahip,
  ayrılmış cargo, linked veya unknown üyelikte hakkın korunması. Fiziksel erişim
  kısıtı uydurmadan geminin seçilen bağımsız cargo'sunun geri alınması.
- Bütün tekli yollarda linked/unknown üyeliği güvenli reddetme; hedef aşımı açık
  politikasının işlem yapmaması ve depo fallback izni vermemesi.
- Kabulden sonra ek ayrılma koşulu eksik/ret ise gemide kalma; dolan geminin
  ayrılması/FIFO replacement, tam manifest, undo engeli ve otomatik depo boşaltmama.
- Aynı işlemde vagon değişimi/gemi değişimi, diğer trenin korunması, yeni açılanlar;
  GC-04 sabit nokta sıralı toplu ayrılma ve dolu replacement'ın tekrar işlenmemesi.
- Yasak yollar, bilinmeyen/aktif olmayan hedefler; her rette özgün root/yard/fleet/
  storage nesneleri, haklar, kuyruk, manifest ve olay listelerinin korunması.
- Ara kaynak önerisi sonrası ikinci kabul kontrolünde kontrollü hata enjeksiyonu:
  kısmi commit veya gerçekleşmiş akış olayı yayınlanmaması.
- Girdi/query/sonuç koleksiyonlarının değişmezliği ve public saf Dart regresyonları.

Normal callback fixture'ları saf/deterministiktir; hata enjeksiyonu testi ikinci
kabul kontrolünü bilerek reddeder ve yalnız rollback sınırını doğrular. Callback
testleri gerçek GC-06/GC-12 üretim motoru değildir. Tur/undo/sonuç motoru test edilmez.

## Korunan GC-04 kapsamı

`ship_management_test.dart` public API üzerinden 21 davranış testi ekler;
önceki 49 testle GC-04 sonunda 70 Game Core testi başarılıydı; bu regresyonlar korunur.

- Tam üç keyfi nokta, geçersiz adet/kimlik/aynı geminin tekrar ataması ve boş noktalar.
- Yaşam döngüsü üyeliği, FIFO aktivasyon, bilinmeyen/aktif olmayan/ayrılmış gemi,
  normal akışta tekrar kullanımı reddetme ve başarısızlıkta aynı snapshot.
- Veri odaklı hedef sınırları/varsayılan toplam; hedef üstü ama toplam içi politikanın
  tamamlanmamış sonucu, eski yerel yükleme sözleşmesinin korunması.
- Kapasite/ağırlığın bağımsızlığı ve sınır eşitliği; checker olmadan kapasite
  adayının kesin hedef sayılmaması; tek/multiple/noTarget/incomplete sonuçları.
- Tek kabul edilmiş hedef yanında deferred alternatif, oyuncu hedefinin ret/yeniden
  doğrulaması, dolan veya replacement sonrası ayrılmış eski hedefin reddi.
- Boş/hedefe ulaşmamış/maksimum ağırlığa ulaşmış geminin ayrılmaması; ek koşulun
  eksik/rejected/deferred/satisfied durumları ve fake Cargo Balance geçişi olmaması.
- 0–5 gemide ilk üç güvenli önizleme, tüketmeme, FIFO baş/son eleman, dış üretici append.
- Tam outgoing manifest/kaynak kimliği, nokta kimliği ve replacement'ın yük almaması;
  ayrılma sonucunda undo engeli ve sonuç koleksiyonlarının değişmezliği.
- İki/üç geminin nokta ID sırası; giriş sırası bağımsızlığı, yetersiz/boş kuyruk,
  dolu yeni gelenlerin aynı işlemde ayrılmaması ve her ilk geminin bir kez kontrolü.
- Tüm yaşam durumlarında cargo kimlik/boyut tutarlılığı; dış giriş mutasyonu,
  eski filo/gemi/kuyruk, public API ve GC-03 regresyonlarının korunması.

Test callback'leri deterministik fixture politikalarıdır, üretim GC-06 motoru değildir.
Kuyruk boşalmasının oyun sonucu ve ayrılma kaydının undo algoritması olduğu test edilmez.

## Korunan GC-03 kapsamı

- Çoklu tren/vagon, değişken aktif sınırlar ve kanonik sahiplik/sıra.
- Kaynak çelişkileri, tekrar eden tren/vagon/yük kimlikleri ve trenler arası boyut tutarlılığı.
- Görünür engelli yük, aktif olmayan kaynağın reddi, doğrudan bloker kimliği.
- A→B→C zinciri, bağımsız D ve tek blokerin birden fazla çocuğu açması.
- Kendine/döngüsel/eksik/vagon dışı/yinelenen ilişkiler; çoklu bloker ve özel
  gizlilik destek sınırları. Döngüler sessizce düzeltilmez.
- Geçerli/engelli/eksik/yanlış kaynak/ikinci kaldırma; eski snapshot'ın korunması,
  yeni erişilebilirler ve son yük sonrası boşalma.
- Başlangıçta tüm vagonlar ve yapılandırılmış sıralı akış; erken değiştirmeme,
  doğru sıradaki bekleyeni aktive etme, son vagon sonrası üretmeme.
- Bir trende kaldırma/akışın diğer trenin aynı snapshot'ını koruması.
- Yan yana/üst üste başlangıç anchor'ları; geometriden erişim uydurmama.
- Sayı/tüketim ölçüleri; aktif/bekleyen yük ayrımı; koleksiyon/sonuç değişmezliği.

## Korunan GC-01/GC-02 regresyonları

Testler `package:game_core/game_core.dart` public girişinden çalışır. GC-01'in
geçerli kimlik, genel geometri, değişmezlik, koleksiyon bütünlüğü, enum ve saf
Dart sınır testleri korunur. Gemiye grid/yönelim girdisi gerektiren fixture'lar
CargoSize ve birim kapasite yaklaşımına güncellenir; oyuncu döndürmesi test edilmez.

- Pozitif/geçersiz boyut tanımları, ağırlık ve birim kapasiteleri.
- Farklı ve üç sabit boyuta bağlı olmayan yükler; boyuttan türeyen ağırlık.
- Kullanılan/kalan kapasite ve ağırlık; iki sınıra ayrı ayrı ve tam ulaşma/aşma.
- Kapasitesi uygun/ağırlığı uygunsuz ve tersi; yinelenen yük kimliği ve tutarsız boyut tanımı.
- Geçersiz, eksik veya eşleştirmesi belirsiz kabulde orijinal verinin aynı kalması.
- Geçerli kabulde yeni gemi snapshot'ı; kaynak nesnenin/kimliğin korunması.
- Bütün adayların değerlendirilmesi; uygun birden çok gemide hedef seçilmemesi.
- Checker bağlantısının accepted/rejected/deferred durumları; tam eşleştirme motoru yok.
- Gemi/depo birim tutarlılığı; koleksiyonların dış giriş mutasyonundan ayrılması.
- Vagon görünürlük ve engel verisinin ayrı/immutable olması; önceki gizli yük
  fixture'ı VG04'ün görünür temel yük şartına göre güncellendi.
- Public paket bağlantısı ve Flutter/Flame/platform bağımsızlığı.

Fixture sayıları üretim boyut-ağırlık tablosu değildir. Yardımcı geometrinin
korunması eski manuel gemi bulmacasının paralel test edilmesi anlamına gelmez.

## Komutlar

Depo kökünde `C:\dev\flutter\bin\dart.bat analyze --fatal-infos`.
`packages/game_core` içinde `C:\dev\flutter\bin\dart.bat test`.
Public API değişikliği nedeniyle `apps/mobile` içinde hedefli bağlantı regresyonu:

```powershell
C:\dev\flutter\bin\flutter.bat test --no-pub test/app_test.dart --plain-name "Mobile application can access Game Core"
```

İlgisiz UI matrisi, APK/iOS/web release, CI ve benchmark çalıştırılmaz.

## Gelecek görevler; henüz doğrulanmış davranış değildir

Tam GameState/tur/hamle, tam eşleştirme, rezervasyon/Future Move, grup/dönüşüm atomikliği,
yeni Cargo Balance, undo/kontrol noktaları, mod kayıtları ve çözücü gerçek
uygulamalarıyla test edilecektir. Her temel bölüm ücretli yardımsız çözülebilmeli;
çözücü zaman aşımı çözülemezlik kanıtı sayılmamalıdır.
