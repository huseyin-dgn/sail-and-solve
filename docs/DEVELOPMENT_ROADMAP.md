# Sail & Solve — Geliştirme yol haritası

## Mevcut uygulama temeli

UI-01–UI-17'nin uygulama ekranı kapsamı önceki aşamalarda geliştirilmiştir:
profil/ayarlar/kalıcı yerel kayıt, misafir hesap, Türkçe/İngilizce, onboarding,
mod/bölüm navigasyonu, yardım, hakkında ve geçici marka varlıkları. Gerçek oyun
başlatma kapalıdır. Gerçek cihaz ve etkileşimli Chrome QA, profesyonel ART,
kimlik doğrulama ve ses motoru tamamlanmış sayılmaz. GC-01 bu alanları değiştirmez.

## GC-01 — Bu görev

- Kesinleşmiş ürün kurallarını belgelere aktarmak.
- Açık kararları ayrı kaydetmek; ürün davranışı uydurmamak.
- Saf Dart, değişmez temel domain veri modelleri ve yapısal doğrulama.
- İlgili birim testleri, statik analiz ve public paket bağlantısının korunması.

Tam motor, sahne, bölüm üreticisi ve çözücü bu aşamanın çıktısı değildir.

## GC-02 — Sonraki görev için önerilen hazırlık; başlanmadı

1. [DECISIONS.md](DECISIONS.md) üzerinden ilgili açık kararları netleştir.
2. Sürümlü bölüm yerleşimi/işgal/erişilebilirlik verisi ve tam doğrulama kapsamını belirle.
3. Tek yetkili durum, komut kabulü, geçersiz işlemin durumu değiştirmemesi ve
   deterministik işlem sırası için küçük, ayrı test edilebilir motor kapsamı tanımla.
4. Onaylanan kapsamla davranış testlerinden başlayarak uygula.

Bu sıralama teknik öneridir; yeni bir oyun kuralı veya GC-02'nin tamamlandığı
iddiası değildir. GC-01'den otomatik olarak GC-02 uygulamasına geçilmez.

## Daha sonraki adımlar; kesin takvim yok

- Fiziksel yerleşim/çakışma, erişilebilirlik, taşıma, üç global gemi/FIFO ve LIFO.
- Future Move zamanlaması/kilit/rezervasyon/iptal/bekleme; diğer mekanikler ve
  kombinasyonları; eşleştirme, undo ve kontrol noktaları.
- Journey/Endless durumları, oturum/ilerleme kayıtları, yardımlar ve kaybetme kontrolü.
- Bölüm formatı/üretimi, çözücü, çözülebilirlik ve zorluk doğrulaması.
- Flame entegrasyonu ile profesyonel ART/Blender, gerçek ses ve titreşim.
- Daha sonra gerçek hesaplar, XP/başarımlar, skorlar/sıralamalar, ekonomi,
  reklam ve satın alma gibi ayrı ürün kapsamları.

Önceki adımların oyun kuralları veya sayısal değerleri bu yol haritasından türetilmez.
