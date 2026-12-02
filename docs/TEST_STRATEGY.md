# Sail & Solve — Test stratejisi

## GC-03 kapsamı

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

Yetkili kaynak-hedef taşıması, üç aktif gemi/FIFO/ayrılma,
LIFO komutları, tam eşleştirme, rezervasyon/Future Move, grup/dönüşüm atomikliği,
yeni Cargo Balance, undo/kontrol noktaları, mod kayıtları ve çözücü gerçek
uygulamalarıyla test edilecektir. Her temel bölüm ücretli yardımsız çözülebilmeli;
çözücü zaman aşımı çözülemezlik kanıtı sayılmamalıdır.
