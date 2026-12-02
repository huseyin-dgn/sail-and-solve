# Sail & Solve — Geliştirme yol haritası

## Mevcut temel

UI-01–UI-17 uygulama ekranları, profil/ayarlar/yerel kayıt ve diller korunur.
Gerçek cihaz/Chrome QA, profesyonel ART, kimlik doğrulama, ses ve oyun sahnesi
tamamlanmış sayılmaz. GC-01 kimlik/değişmez domain temelini sağlamıştır;
manuel gemi yerleşimi varsayımları GC-02 Revised ile replaced durumundadır.

## GC-02 Revised — Tamamlanan temel

- Sort Puzzle/dokunarak seçim ve otomatik yük kabulü mimarisine geçiş.
- Veri odaklı boyut, kapasite birimi, boyuttan ağırlık; gemi/depo toplamları.
- Gerekçeli kabul doğrulaması, hedef seçmeyen aday değerlendirmesi, değişmez
  tek-gemi snapshot yüklemesi ve GC-06 checker bağlantısı.
- Vagon görünürlüğü/engel/kaynak bildirimi için veri temeli; çözüm algoritması yok.
- Dokuz belge, ilgili regresyonlar ve saf Dart sınırının doğrulanması.

Tam oyun motoru veya otomatik hedef seçimi bu aşamanın çıktısı değildir.

## GC-03 — Tamamlanan kapsam

Mevcut Train/Wagon genişletildi; çoklu tren sahipliği, başlangıç anchor/kat
verisi, doğrudan engel doğrulaması/sorguları, kaynak kaldırma snapshot'ı ve
bağımsız vagon akışı eklendi. Her tren tüm-vagonlar veya yapılandırılmış sıralı
politika kullanır. VG01–VG06 uygulandı; çoklu bloker ve özel gizleme davranışları
üretim politikası belirlenene kadar güvenli biçimde sınırlandırıldı.

GS01–GS03 ve DP01–DP04 onaylandı: tek uygun gemiye otomatik, çok gemide oyuncu
seçimi; uygun gemi yokken isteğe bağlı depo, uygun gemi varken depo yasağı;
LIFO üst yüküne dokunarak gönderme, otomatik depo boşaltmama; dolu depo reddi
tek başına kaybetme değil; Journey önceden belirli/Endless deterministik gemi
sırası; gemi değişimi mantıksal olarak anlık. Bunlar GC-03'te yürütülmedi.

## Sonraki ayrı görevler — başlanmadı

| Görev | Kapsam |
| --- | --- |
| GC-04 | Üç sabit nokta, global en fazla üç aktif gemi, FIFO, görünür üçlü, ayrılma/anlık mantıksal yerine gemi; GS01/DP03/DP04 yürütmesi. |
| GC-05 | LIFO depo taşıma komutları, kapasite, sınırlı gemiden dönüş ve bağlı yük kısıtı. |
| GC-06 | Renk/kategori/kelime/özellik ve AND/OR, çevrimdışı koşul/ipuçları değerlendirmesi. |
| GC-07 | Kaynak/hedef doğrulamalarıyla atomik global taşıma; kaynak önerisi tek başına commit edilmez. |
| GC-12 | Linked Cargo atomik grup komutları ve global bütünlük. |

Daha sonra Future Move/kilit/rezervasyon, Consequence, atomik Linked Cargo,
otomatik yüklemeye uygun Cargo Balance, dönüşüm/köken, undo/kontrol noktaları,
Journey/Endless kayıtları, yardım, çözücü/üretim ve bölüm doğrulaması gelir.
Profesyonel görseller, Flame/Blender, ses, hesaplar, XP/ekonomi/sıralamalar ve
ücretli ürünler ayrı kapsamlar olarak kalır; değer/takvim belirlenmez.

GC-03'ten GC-04'e kendiliğinden geçilmez. Önce ilgili [açık kararlar](DECISIONS.md)
ve test edilebilir sınırlı kapsam netleştirilmelidir.
