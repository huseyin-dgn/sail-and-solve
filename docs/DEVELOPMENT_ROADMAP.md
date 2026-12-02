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

## GC-04 — Tamamlanan kapsam

GC-04.01–GC-04.14: üç sabit nokta/global en fazla üç aktif gemi, üyelikten yaşam
döngüsü, veri odaklı doluluk hedefi, fiziksel aday/tam hedef ayrımı, tekli/çoklu
hedef sonuçları ve güncel hedefi yeniden doğrulama, yerel değişmez yük kabulü,
genişletilebilir ayrılma koşulları, FIFO/güvenli üçlü önizleme, mantıksal anlık
replacement, başlangıç hazırlarıyla ID sıralı sonlu toplu ayrılma ve boş kuyruk
uygulandı. Ayrılan manifest/undo engeli bilgisi korunur. GS01 ve DP04 yürütülür;
DP03'ün tanımlı kuyruk kısmı hazır, Endless üreticisi yoktur.

GC-06 checker sözleşmesi tam eşleştirme motoru değildir. Hedef üstü/toplam içi
yükün kabul politikası açık ve `requiresPolicy` sonucuyla korunur. Cargo Balance,
rezervasyon, global taşıma ve oynanabilir sahne bu tamamlanmanın parçası değildir.

## Sonraki ayrı görevler — başlanmadı

| Görev | Kapsam |
| --- | --- |
| GC-05 | LIFO depo taşıma komutları, uygunluk, sınırlı gemiden dönüş ve bağlı yük kısıtı; GC-03 kaynak ve GC-04 hedef snapshot'larını atomik birleştirme entegrasyonu. |
| GC-06 | Renk/kategori/kelime/özellik ve AND/OR, çevrimdışı koşul/ipuçları değerlendirmesi. |
| GC-07 | Kaynak/hedef doğrulamalarıyla atomik global taşıma; kaynak önerisi tek başına commit edilmez. |
| GC-12 | Linked Cargo atomik grup komutları ve global bütünlük. |

Daha sonra Future Move/kilit/rezervasyon, Consequence, atomik Linked Cargo,
otomatik yüklemeye uygun Cargo Balance, dönüşüm/köken, undo/kontrol noktaları,
Journey/Endless kayıtları, yardım, çözücü/üretim ve bölüm doğrulaması gelir.
Profesyonel görseller, Flame/Blender, ses, hesaplar, XP/ekonomi/sıralamalar ve
ücretli ürünler ayrı kapsamlar olarak kalır; değer/takvim belirlenmez.

GC-04 tamamlandığında durulur; GC-05 başlatılmadı. İlgili
[açık kararlar](DECISIONS.md) sonraki görevin kapsamıyla değerlendirilmelidir.
