# Sail & Solve — Özgün mekanikler

Durum: kesinleşmiş ürün kuralları; GC-01'de bu mekaniklerin davranışları veya
yapılandırma sınıfları uygulanmamıştır. Her mekanik bağımsız etkinleştirilebilir
ve diğerleriyle birlikte kullanılabilir olacaktır.

## GM01 — Future Move

- Belirli konteynerler gecikmeli taşınır; gecikme miktarı bölüm ve konteyner
  verilerinden gelir ve işlem öncesinde oyuncuya gösterilir.
- Normal ve gecikmeli taşıma birlikte kullanılabilir.
- Bekleyen konteyner kaynakta kilitli kalır; altındaki/arkasındaki erişilemeyen
  yükleri açmaz. Hedefte gereken kapasite rezerve edilir.
- Bekleyen işlem sayısı ve iptal hakkı bölüm tarafından sınırlandırılır.
- Başarılı iptal bir tur tüketir; ilgili kilit ve rezervasyonları kaldırır.
- Bir tur bekleme ve en yakın bekleyen işlemin tamamlanmasına kadar ilerleme
  seçenekleri vardır. İlerletilen her tur, hamle sınırı varsa bir hamle hakkı tüketir.
- Tamamlanma deterministiktir. Kaybetme kararı verilmeden önce bekleyen işlemler değerlendirilir.
- Eşzamanlı tamamlanmaların bağlayıcı sırası ve hamle sınırındaki bütün sınır
  durumları açık karardır; GC-01 bir zamanlayıcı oluşturmaz.

## GM02 — Consequence

- İki bağlantılı yükleme alanı olabilir. Transfer yönü bölüm yapılandırmasına
  bağlıdır: tek veya çift yönlü olabilir.
- Geçici depo ortak veya alanlara özel olabilir; gemi erişimi alanlara göre değişebilir.
- Global aktif gemi sayısı yine üçtür.
- Transfer noktası bölüm verisinden gelir ve kapasitesi sınırsızdır.
- Bölüm politikasına göre doğrudan geçiş veya sınırsız bekletme için kullanılabilir.

**Tasarım riski:** sınırsız bekletme, LIFO geçici depoyu ve bulmaca zorluğunu
işlevsiz bırakabilir. Bu kesinleşmiş kapasite kuralı sessizce daraltılmaz;
etkin politikalar, hedefler ve çözülebilirlik/zorluk doğrulaması sonraki tasarımda
birlikte değerlendirilmelidir. Bu belge yeni bir transfer sınırı koymaz.

## GM03 — Linked Cargo

- Gruplar iki veya üç konteynerdir; üyeler aynı vagondadır ve aynı renk/kategoriye sahiptir.
- Taşınma için bütün üyeler erişilebilir olmalıdır.
- Grup taşıması atomiktir. Üyeler tek işlemde farklı uygun hedeflere gönderilebilir;
  hedeflerin tamamı geçerli değilse hiçbir üye taşınmaz.
- Gecikmeli grup taşıması tek işlem olarak aynı anda tamamlanır; bütün hedef
  kapasiteleri rezerve edilir.
- Bağlı konteynerler gemiden depoya geri alınamaz.
- Dönüşüm yalnızca bütün grup uygun tarifi sağladığında ve grup bütünlüğü korunarak yapılabilir.
- Farklı hedefleri seçmenin kullanıcı etkileşimi ve komut veri biçimi açık karardır.

## GM04 — Cargo Balance

- Ön/arka ve sağ/sol ağırlık dengesi kullanılır. Gemi kapasitesinin alan ve
  maksimum ağırlık boyutları vardır; kabul edilebilir fark bölümden gelir.
- Oyuncu yerleşimi seçer; gemideki mevcut yükler yeniden düzenlenemez.
- Dengesiz yükün kabul edilmesi bölüm yapılandırmasına bağlıdır.
- Denge zorunluysa gemi bütün geçerli ayrılma koşullarını sağlamadan ayrılamaz.
- Ağırlık sayısal ve hafif/orta/ağır sınıflandırmasıyla gösterilebilir.
- Ağırlık değerleri, sınıflandırma eşikleri ve denge formülü açık karardır.
  GC-01 ağırlık merkezi veya moment hesabı seçmez.

## GM05 — Cargo Transformation

- Özel istasyonda birleştirme, parçalama ve özellik dönüştürme desteklenir.
- Haklar sınırlıdır; dönüşüm anlıktır ve bölümde tanımlı geçerli tarifle yapılır.
  Tarif dışı serbest dönüşüm yoktur.
- İşlemler atomiktir; izinsiz yük çoğaltılması veya kaybı önlenmelidir.
- Orijinal yük kökeni korunur. Çıktılar gönderildiğinde orijinallerin tamamlanması
  doğru takip edilir; yalnızca çıktı sayısını saymak yeterli değildir.
- Bağlı grup ancak uygun tarif ve korunmuş grup bütünlüğüyle dönüştürülebilir.
- Kesin tarif/köken veri şeması ve doğrulama yöntemi açık karardır; bu görevde
  dönüşüm motoru veya temsili tarif üretilmez.
