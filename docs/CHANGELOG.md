# Değişiklik kaydı

## Unreleased — GC-03

- Mevcut Train/Wagon genişletildi: çoklu tren, kanonik kaynak/sıra, yaşam durumu,
  yapılandırılmış tüm-vagonlar/sıralı akış, başlangıç anchor/kat verileri.
- VG01–VG06 doğrudan engel sorguları, deterministik grafik doğrulaması,
  kaynak kaldırma snapshot'ı, yeni erişilebilirler ve kimlik-only kaldırma makbuzları.
- GS01–GS03 ve DP01–DP04 tasarım onayları kaydedildi; gemi/depo yürütme
  motoru, FIFO, global taşıma ve tur motoru uygulanmadı.
- Çoklu doğrudan bloker ve özel gizli temel yük davranışları açık/sınırlı;
  görünür engellenen yüklerin özellikleri gizlenmez. Önceki farklı varsayımlar
  karar kaydında geçmişleri korunarak değiştirildi.
- Sayı/tüketim sorguları ve ilgili yeni testler; CargoSize/gemi/depo/public paket regresyonları korundu.
- Yeni runtime bağımlılığı veya mobil UI değişikliği yoktur.
- Takip edilmeyen, referansı/çalışan süreci olmayan tek kullanımlık
  `build/revise_gc02_docs.py` kaldırıldı; başka build/kullanıcı dosyasına dokunulmadı.
- Başlangıç commit'i `26daa0a`; sonraki aşamalar başlatılmadı.

## Unreleased — GC-02 Revised

- Ürün temeli otomatik yüklemeli Sort Puzzle olarak düzeltildi. GC-01 manuel
  gemi yerleşimi/döndürme/istifleme varsayımları karar kaydında replaced/superseded olarak işaretlendi.
- CargoSize tabanlı kapasite/ağırlık; genişletilmiş kelime/özellik metadatası;
  gemi/depo türetilmiş toplamları ve temel tutarlılık doğrulaması.
- Saf kabul doğrulaması, anlamlı ret/bekleyen eşleştirme sonuçları, öncelik
  seçmeyen aday değerlendirmesi ve değişmez tek-gemi snapshot yüklemesi.
- Vagon kaynak/görünürlük/engel bildirimleri; genel geometri yardımcı kullanımda korundu.
- Dokuz belge ve yeni/değişen birim testleri. Yeni bağımlılık veya UI değişikliği yok.
- GC-03 erişim motoru, GC-04 kuyruk/ayrılma, GC-05 depo komutları, GC-06 tam
  eşleştirme ve özgün mekanik motorları uygulanmadı.

GC-01'in aşağıdaki tarihsel kaydı korunur; güncel model/kurallar yukarıdaki
revizyon ve diğer güncel belgelerden okunmalıdır. Başlangıç commit'i `3065a0e`.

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
