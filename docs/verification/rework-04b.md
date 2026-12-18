# Experience Rework 04B

2026-12-17 · `develop` · Commit/push yapılmadı. 04A yerleşimi korundu.

## Gerçek neden

Üretim İzmir Körfezi Bölüm 3, `advanced-generated-v1/17/2/allFive/manual/holding/shared/forward/0`, gerçek `HarborSession` komutlarıyla yeniden üretildi. Bağlı altın grup Gemi C'ye 2 ön sol / 2 arka sol / 1 ön sağ ağırlıkla yüklenir; ham altın gerçek convert tarifinden geçirilir; bekleyen grup gerçek bekleme komutuyla tamamlanır; bağımsız 1 ağırlıklı çıktı arka sağa yüklenir. Sonuç: **4/4 yük, 6/6 ağırlık, sol/sağ 4/2, ön/arka 3/3, depo 0/4**. Gemi dengesiz kaldığı için ayrılmaz.

Gemideki dört yükün kaynağı `activeShip`, erişilebilirliği `true`, engelleyen arena yükleri listesi boştur. Aktif alan ve depo bu denemede uygundur. **Arena blokajı gemi yüklerine uygulanmıyor.** Gerçek engeller:

- Üç yük bağlı grubun üyesidir; mevcut Core tek tek gemiden çıkarmayı `linkedCargoNotRetrievable` ile reddeder. Grubun eski vagon taşıma sorgusu artık `sourceChanged` döndürür.
- Bağımsız dönüşüm çıktısı için bölümün geri taşıma hakkı **0**; ret `noRetrievalRights`. Depodaki dört boş yer bir geri taşıma hakkı değildir. Bu bölümde yardım politikası da yoktur.

Eski bilgi penceresindeki aynı isimli buton yalnızca kimlik döndürüp `_tapCargo` seçim akışına giriyordu; doğrudan depoya taşıma değildi. Bağlı grup seçimi reddedildiğinde genel arena “engellenmiş konteyner” mesajı çıkıyor, bağımsız fakat haksız seçimde de taşıma gerçekleşmiyordu. Yeni akış sorgunun gerçek nedenini gösterir; geçerli seçim, açık onay sonrası normal **gemi→depo** komutuyla taşınır.

Bu tam üretim durumuna ücretsiz kurtarma eklenmedi. Core, haklar, içerik, bağlı grup politikası ve kayıtlar değiştirilmedi. Aynı üretim bölümünün doğru bölge seçimleriyle **4/4 ve 6/6 dengeli ayrılması** ayrıca doğrulandı. Geçici dengesiz yükleme yasaklanmadı.

## Değişiklikler

- `apps/mobile/lib/presentation/prototype/balance_deck.dart` (yeni): mevcut sanatla dört bölge; gerçek yük numarası, ağırlık, seçili/yeni yük ayrımı. Yük alanı ve ağırlık kapasitesi ayrı; iki eksen, tolerans ve ikon/renk/açıklama.
- `ship_manifest.dart` (yeni, aynı dizin): gemi harfi/kabul rengi, gerçek doluluk, güverte, depo ve hak bilgisi; seçili yük için Depoya taşı, onay/iptal, gerçek nedenler. Dengeyi düzelt geçerli bir yük seçip depoya alma/yeniden yükleme yolunu açıklar; yasal seçim yoksa nedenlerini gösterir.
- `manual_balance_picker.dart`: gemideki mevcut yükler de ön izlemede görünür. Tam geçerli seçimde gerçek `previewBalance`; eksik bağlı atamalarda mevcut denge açıkça etiketlenir. Ön izleme kesin ayrılma vaadi taşımaz. Scroll ve sabit onay/iptal; oturum/sürüm/alan eskimesinde onay kapalı.
- `dense_harbor_screen.dart`: bilgi penceresinden onaylanmış yük çıkarmayı mevcut komuta bağlar; iptal/eski oturumda komut göndermez. Seçim retlerini genel blokaj yerine gerçek nedenle açıklar. 04A ana ekran alan dağılımı değiştirilmedi.
- `prototype_l10n.dart`: bağlı grup, aktif alan, bekleyen depo, ayrılmış/inaktif gemi nedenleri.

Gemi bilgisi ve yerleştirme onaylarının callback'i tekrar çağrılsa da ikinci işlem gönderilmez; modal kilidi `finally` ile temizlenir. Yeni grafik/sprite veya bağımlılık yok.

## Doğrulama

- **Core 74 başarılı**: `rework_04b_retrieval_test.dart`, `manual_cargo_balance_test.dart`, `cargo_balance_final_test.dart`, `cargo_balance_integration_test.dart`. 4/4 dengeli ayrılma, dengesiz bekleme, gerçek depo taşıması ve yeniden yüklemeyle düzeltme, dolu depo, hak yokluğu, ayrılmış kaynak, bağlı yükler, alan/Future Move ve mevcut politikalar. Üretim Core kaynakları değiştirilmedi.
- **Mobil 38 başarılı**: yeni `apps/mobile/test/rework_04b_test.dart` ve mevcut `manual_cargo_balance_mobile_test.dart`, `cargo_balance_mobile_test.dart`. Gerçek üretim senaryosu, onay/iptal, çift callback, eski seçim, 320×568 / 375×667 / 393×852 / 430×932, metin ölçeği 1/2 ve SafeArea. Yardımcı: `test/support/rework_04b_scenes.dart`.
- `flutter analyze --no-pub`: **No issues found**. Dart format ve `git diff --check`: temiz. Loglar `build/rework-04b/` altında. Genel regresyon çalıştırılmadı.

Üç native Flutter görüntüsü üretildi, açıldı ve incelendi:

- `build/rework-04b/screenshots/load-placement.png`: gerçek İzmir 3; üç mevcut yük + yeni altın çıktının canlı ön izlemesi.
- `build/rework-04b/screenshots/unbalanced-ship.png`: gerçek 4/4 dengesiz Gemi C; sıfır hak ve bağlı yüklerin ret nedenleri.
- `build/rework-04b/screenshots/recovery-reload.png`: **ayrı mevcut geliştirme denge örneği**, üretim İzmir 3 değildir. Mevcut geri taşıma hakkıyla ağır yük gerçekten depoya alınır; yeniden yükleme ön izlemesi 5/3 ve 5/3 dağılımla mevcut 2 toleransı sağlar. Görüntü onaydan hemen öncedir; test ardından onaylayıp geminin gerçekten ayrıldığını doğrular. Core regresyonu ayrıca bağımsız 4/4–6/6 örneğinde iki ücretli geri taşıma/yeniden yüklemeyle 3/3–3/3 ayrılmayı doğrular.

Küçük telefonlarda içerik kaydırılır; eylemler erişilebilir kalır. Fiziksel iPhone/Chrome kontrolü yapılmadı. Açık sınırlama: üretim İzmir 3'teki söz konusu durum mevcut hak/bağlı yük kurallarıyla depodan kurtarılamaz; UI bunu artık doğru açıklar. Diğer paketlere geçilmedi, mevcut kullanıcı değişiklikleri korundu.
