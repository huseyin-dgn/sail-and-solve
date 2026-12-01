# Sail & Solve — Oyun tasarımı

Durum: GC-01 ürün şartnamesi ve temel domain modelleri. Bu belge ürün yönünü
tanımlar; belgelenen davranışların motor içinde uygulanmış olduğu anlamına gelmez.

## Kesinleşmiş ürün yönü

- Dikey ekranda izometrik 2.5D liman bulmacası; yükler tren vagonlarından alınır,
  sürükle-bırak ile taşınır ve temel hedef olan gemilere gönderilir.
- Yerleşim kare hücreli ızgaradır. Konteynerlerin boyutları bölüme göre değişir,
  farklı sayıda hücre kaplayabilir ve 90 derece döndürülebilir.
- Oyuncu gemide yükleme konumunu seçer. Fiziksel alan, maksimum ağırlık,
  erişilebilirlik ve etkin mekanikler birlikte dikkate alınacaktır.
- Üç sabit yükleme noktası ve global olarak üç aktif gemi vardır. Consequence
  etkin olduğunda da bu sayı alan başına üçe dönüşmez.
- Geçici depo LIFO, gemi kuyruğu FIFO çalışır; sıradaki üç gemi görünür.
- Tüm temel bölümler ücretli yardım olmadan çözülebilir olmalıdır.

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

## Gelecek ürün kapsamı; GC-01'de uygulanmaz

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
aşamasına aittir. GC-01 yeni grafik veya oynanabilir sahne üretmez.

İlgili belgeler: [kurallar](GAME_RULES.md), [mekanikler](GAME_MECHANICS.md),
[açık kararlar](DECISIONS.md), [yol haritası](DEVELOPMENT_ROADMAP.md).
