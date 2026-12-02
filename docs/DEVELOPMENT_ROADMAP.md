# Sail & Solve — Geliştirme yol haritası

## Mevcut temel

UI-01–UI-17 uygulama ekranları, profil/ayarlar/yerel kayıt ve diller korunur.
Gerçek cihaz/Chrome QA, profesyonel ART, kimlik doğrulama, ses ve oyun sahnesi
tamamlanmış sayılmaz. GC-01 kimlik/değişmez domain temelini sağlamıştır;
manuel gemi yerleşimi varsayımları GC-02 Revised ile replaced durumundadır.

## GC-02 Revised — Bu görev

- Sort Puzzle/dokunarak seçim ve otomatik yük kabulü mimarisine geçiş.
- Veri odaklı boyut, kapasite birimi, boyuttan ağırlık; gemi/depo toplamları.
- Gerekçeli kabul doğrulaması, hedef seçmeyen aday değerlendirmesi, değişmez
  tek-gemi snapshot yüklemesi ve GC-06 checker bağlantısı.
- Vagon görünürlüğü/engel/kaynak bildirimi için veri temeli; çözüm algoritması yok.
- Dokuz belge, ilgili regresyonlar ve saf Dart sınırının doğrulanması.

Tam oyun motoru veya otomatik hedef seçimi bu aşamanın çıktısı değildir.

## Sonraki ayrı görevler — başlanmadı

| Görev | Kapsam |
| --- | --- |
| GC-03 | Vagon yerleşimi, erişim bağımlılıkları, kaldırma/açılma; ilgili açık kararlar netleşmeli. |
| GC-04 | Üç sabit nokta, global en fazla üç aktif gemi, FIFO, görünür üçlü, ayrılma ve yerine gemi. Hedef önceliği ayrıca kararlaştırılmalı. |
| GC-05 | LIFO depo taşıma komutları, kapasite, sınırlı gemiden dönüş ve bağlı yük kısıtı. |
| GC-06 | Renk/kategori/kelime/özellik ve AND/OR, çevrimdışı koşul/ipuçları değerlendirmesi. |

Daha sonra Future Move/kilit/rezervasyon, Consequence, atomik Linked Cargo,
otomatik yüklemeye uygun Cargo Balance, dönüşüm/köken, undo/kontrol noktaları,
Journey/Endless kayıtları, yardım, çözücü/üretim ve bölüm doğrulaması gelir.
Profesyonel görseller, Flame/Blender, ses, hesaplar, XP/ekonomi/sıralamalar ve
ücretli ürünler ayrı kapsamlar olarak kalır; değer/takvim belirlenmez.

GC-02'den GC-03'e kendiliğinden geçilmez. Önce ilgili [açık kararlar](DECISIONS.md)
ve test edilebilir sınırlı kapsam netleştirilmelidir.
