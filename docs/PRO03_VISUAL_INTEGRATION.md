# PRO-03 — İlk sprite entegrasyonu

Temel: kullanıcının sail-current-source.zip dosyasındaki PRO-02 kaynakları.
Önceki PRO-03 art-assets patch'indeki 43 varlık `assets/art/` içinde gereklidir.
Bu patch yeni altın gemi sprite'ını ve sunum bileşenini ekler; mevcut varlık
kaydı değişmez. Altın gemi turkuaz gemi grafiğinden renklendirilmiştir.

- DenseCargoVisual: bağımsız konteyner sprite'ı, kilit göstergesi ve açılma vurgusu.
  Mevcut hit-test clip'i, yerleşim, kimlik, sürükleme ve seçim sözleşmesi korunur.
  Sprite'lar mevcut çizim sınırlarına sığdırılır; nihai açı/ölçek uyumu görsel QA gerektirir.
- DenseArenaCanvas: liman zemini, ray ve dekoratif tren/vagon; gerçek cargo çizim sırası aynı.
- DenseHarborScreen: su, iskele, boş gemi ve gerçek yük sprite'ları, depo görseli,
  geçerli bırakma hedefi vurgusu, mevcut ayrılma/geliş ve uçuş animasyonları.
  Masaüstünde sınırlandırılmış sahne genişliği ve daha geniş başlangıç kamera görünümü.
- Duraklatma, seçim ve onay diyalogları ile gerçek terminal sonuçları krem/altın temalı.
  Gemi seçim diyalogu erişilebilir dokunma alternatifi için korunur.
- Core, bölüm verileri, HarborSession, HarborDragController, navigasyon ve menüler değişmez.
  PRO-01 klasik ekran değişmez. LIFO/FIFO, undo, haklar ve tüm gerçek oyun kararları Core'dan gelir.

## Doğrulama sınırı

Kaynak ZIP ile patch uygulanabilirliği ve ters uygulama kontrol edilmiştir.
Bu ortamda Flutter/Dart SDK yoktur. Yeni test ve mevcut widget testleri, statik analiz,
web derleme, ekran görüntüsü, gerçek cihaz ve performans doğrulaması henüz yapılmamıştır.

## Kalan görsel işler

Nihai düzensiz ve yoğun bölüm yerleşimleri, cihaz üzerinde sprite ölçeği/örtüşme kontrolü,
gemi güverte konumları, görsel zemin/çevre kompozisyonu ve animasyon cilası.
Sabit sprite işaretleri kabul koşulu değildir; gelecekteki kategori/özellik simgeleri gerçek
oyuncu görünümünden üretilecek. Depo illüstrasyonundaki fiziksel bölmeler kapasite değildir.
Vagonlar arası engelleyici politikası ve GC-10–20 bu patch kapsamı dışındadır.
