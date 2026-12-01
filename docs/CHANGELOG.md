# Değişiklik kaydı

## Unreleased — GC-01

### Eklenenler

- Kesinleşmiş temel kurallar, GM01–GM05, eşleştirme, Journey/Endless, yardım
  ve çözülebilirlik şartlarının dokümantasyonu.
- `GAME_DESIGN`, `GAME_RULES`, `GAME_MECHANICS`, `ARCHITECTURE`, `LEVEL_FORMAT`,
  `TEST_STRATEGY`, `DEVELOPMENT_ROADMAP`, `DECISIONS` ve bu değişiklik kaydı.
- Saf Dart domain kimliği, ızgara boyutu/koordinatı ve 90 derece yönelimleri;
  konteyner özellik/verisi, tren/vagon, gemi/kapasite/yükleme noktası, geçici
  depo, oyun modu ve zorluk tanımları.
- Runtime değer doğrulaması, değişmez koleksiyon snapshot'ları ve kimlik bütünlüğü testleri.
- Açık kararlar ve Consequence sınırsız bekletme riski.

### Korunanlar ve sınırlar

- `gameCorePackageName` ve public paket giriş noktası korunur; domain tipleri ek olarak export edilir.
- Yeni bağımlılık veya Flutter/Flame/platform erişimi yoktur.
- Mobil uygulama ekranları ve mevcut kullanıcı verisi değiştirilmez.
- Motor, taşıma, kuyruk algoritması, fiziksel çözüm, zamanlayıcı, eşleştirme,
  dönüşüm, bölüm üretimi/çözücüsü veya sayısal denge/ekonomi kuralları uygulanmaz.
- Gerekli analiz/test sonuçları çalışma raporunda belirtilir; belgelenmiş ürün
  davranışları uygulanmış motor özellikleri olarak raporlanmaz.

## Önceki temel

GC-01 başlangıcı: `7f1ee13` (Phase 1C uygulama, dil desteği, mod navigasyonu
ve geçici marka kimliği). Önceki rapor: 40 mobil test ve temiz analiz. Bu,
GC-01 sırasında aynı mobil matrisin yeniden çalıştırıldığı anlamına gelmez.
