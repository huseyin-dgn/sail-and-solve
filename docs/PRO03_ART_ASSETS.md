# PRO-03 — Oynanış grafik varlıkları

Bu paket grafik katmanının ilk teslimidir; PRO-02 sahnesini henüz değiştirmez.
Mevcut Flutter `assets/art/` kaydını kullanır. Game Core, navigasyon ve menü
kaynakları değiştirilmez. Görseller önceki onaylı konseptlerden ayrılmıştır;
boş gemiler aynı görsel ailede yeniden üretilmiştir.

## Varlıklar

- `game_cargo_{blue,teal,coral,gold,cream}_{small,long}.webp`: 10 bağımsız yük.
- `game_boat_{blue,teal,coral}.webp`: 3 boş güverte; gerçek yükler ayrı çizilir.
- `game_locomotive.webp`, `game_wagon_{standard,short,long,rail,stack}.webp`.
- `game_depot.webp`, `game_crane.webp`, `game_warehouse.webp`.
- `game_pier_{square,long,corner,tee}.webp`, `game_dock_{1,2,3}.webp`.
- `game_bollard.webp`, `game_bollard_pair.webp`, `game_rope_bollard.webp`,
  `game_anchor_sign.webp`, `game_anchor_flag.webp`, `game_crates.webp`,
  `game_parcel.webp`, `game_barrels.webp`, `game_rope_spool.webp`,
  `game_lifebuoy.webp`, `game_cone.webp`, `game_lamp.webp`, `game_winch.webp`.
- `game_water.webp`: su yüzeyi, dekoratif arka plan.

## Entegrasyon kuralları

- Görsel varlık adı hiçbir eşleştirme veya kapasite kuralını belirlemez.
  Renk/özellik simgeleri ve kapasite göstergeleri gerçek GameQueries verisinden
  gelmelidir. Konteynerlerdeki basılı dekoratif işaretler ek kural değildir.
- Gemilerin kabul bilgisi ve doluluğu canlı veriden gösterilir. Boş gemi üzerine
  gerçek yükler ayrı sprite olarak çizilir; altın renkli gemi gövdesi yoktur,
  gerektiğinde kabul rengi ayrı işaretle gösterilir.
- Depo illüstrasyonundaki üç açıklık dekoratiftir, LIFO kapasitesi değildir.
  Deponun gerçek yükleri ve kapasitesi ayrı çizilir.
- Arena projeksiyonu, çizim sırası ve hit test aynı koordinat dönüşümünü paylaşır.
  Mevcut Core engelleyici ilişkileri korunur. Erişilemez yükler sürüklenemez.
- Gemi hedefleri doğrudan sahne üzerinde vurgulanır; dokunma alternatifi korunur.
  Bırakma anında mevcut oturum/sürüm/komut doğrulaması yeniden kullanılır.
- Menü/rehber UI'sına dokunulmaz. Duraklatma ve sonuç panelleri mevcut altın/krem
  bileşenlere uyarlanır; gerçek Core sonuçları dışında yıldız/ödül uydurulmaz.
- Oyun motoru ikinci kez uygulanmaz; tüm animasyonlar görsel ve olay tabanlıdır.

## Durum

Varlıklar ayrı WebP dosyalarıdır. Patch sadece yeni dosya ekler. Flutter derleme,
gerçek cihaz testi ve PRO-02 sahnesine bağlama henüz yapılmamıştır. Yerel PRO-02
commit 8203458 kaynakları alınmadan canlı sahne kodu değiştirilmemelidir.
