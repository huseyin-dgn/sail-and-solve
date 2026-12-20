# 04D-2 — Bağlamsal etkileşimli öğreticiler

Tarih: 19 Aralık 2026. Dal: `develop`. Baseline: `0f51c1407c7d5af964e0e217f063d18ce02db346`.

## Son karar — kompakt responsive yerleşim

Bu bölüm 04D-2 Final Compact Responsive Layout talimatının güncel sonucudur. Aşağıdaki UI polish bölümü ve eski kalite kapıları önceki aşamaların tarihsel kaydıdır. Kullanıcının yeni kararı küçük ekranlardaki panoramanın kaldırılmasını açıkça onayladı; önceki küçük ekranların birebir korunması şartının yerini bu karar aldı. 393×852/430×932 ve tablet dalı korunur.

### Merkezi politika ve yerleşim

`GameplayViewportPolicy`, SafeArea ve klavye insets'i çıktıktan sonra gerçek kullanılabilir viewport'u kullanır. **Genişlik <600**, kullanılabilir yükseklik genişlikten fazla ve kullanılabilir yükseklik **700 + 24 × (metin ölçeği − 1)** pikselden azsa kompakt başlık seçilir. Metin ölçeği katkısı 1–2 aralığında sınırlandırılır. Model adı veya birebir ekran çözünürlüğü koşulu yoktur.

Ölçülen 24 px üst / 16 px alt SafeArea ile küçük ekranların kullanılabilir yükseklikleri 528/600/627, normal ekranların 812/892 px'dir. 700 px eşiği bu grupları ayırır; ölçek 2'deki 724 px eşiği başlığın yaklaşık 22 px ek metin ihtiyacına pay bırakır. Testte aynı 390×750 viewport'un ek SafeArea ile veya metin ölçeği artınca kompakt karara geçmesi de doğrulandı. Tablet ve yatay görünüm kompakt dalı kullanmaz.

Kompakt başlıkta dekoratif `bridge.webp` katmanı ve panorama çerçevesi hiç oluşturulmaz; gizli kutu/placeholder yoktur. Profil/logo/para/ayar satırının mevcut tasarımı korunur. Bilgi kontrolü başlığın soluna, gerçek liman adı ve bölüm rozeti ortadaki lacivert-altın yüzeye yerleşir; pause sağda kalır. Mevcut yardım/checkpoint kontrolleri aynı callback'lerle başlıkta tutulur. Liman metni okunabilir 16 px temel boyuttadır; taşan uzun ad ellipsis ile sunulur ve tam metin semantikte korunur. Bilgi/pause hedefleri 44×44'tür. Ölçek 2'de başlık içeriğe göre büyür; bütün ekran küçültülmez.

Gemi bandı, A/B paneli, depo, dönüşüm ve alt düğmeler yeniden tasarlanmadı. Serbest kalan yükseklik mevcut `Expanded` arena ve `ArenaCameraProjection.fit` üzerinden kullanılır. Dünya koordinatları, footprint, katmanlar, örtüşmeler ve hit-test dönüşümleri değiştirilmedi. Yeni kamera/zoom kontrolü yoktur. Panorama görselini kompakt sahneler için açıkça preload eden ekran görüntüsü yardımcısı da artık bu yüklemeyi atlar. Gemi bandının mevcut liman arka planı korunur.

### Gerçek RenderBox ölçümleri

Önceki ölçümler `compact-before/arena-metrics.json` içinde korunmuştur. Yeni ölçümler gerçek Flutter render transformlarından alınır; piksel karşılaştırması önceki baseline dosyalarını kullanır. [Ham ölçümler](../../build/rework-04d-2/compact-measurements.json), [hesap ve piksel karşılaştırması](../../build/rework-04d-2/compact-comparison.json).

| Ekran   | Önceki arena | Yeni arena | Yükseklik kazancı | Alan kazancı |  Artış | Yeni yük sınırları, G×Y px |
| ------- | -----------: | ---------: | ----------------: | -----------: | -----: | -------------------------- |
| 320×568 |      264×139 |    264×183 |             44 px |   11.616 px² | %31,65 | 30,10–60,21 × 28,30        |
| 360×640 |      296×185 |    296×229 |             44 px |   13.024 px² | %23,78 | 38,60–77,20 × 36,28        |
| 375×667 |      311×212 |    311×256 |             44 px |   13.684 px² | %20,75 | 43,05–86,09 × 40,46        |
| 393×852 |      317×385 |    317×385 |                 0 |            0 |     %0 | 69,07 × 64,93              |
| 430×932 |      354×409 |    354×409 |                 0 |            0 |     %0 | 49,41–98,82 × 46,44        |

Yük boyutları görünür gerçek `PhysicalCargoToken` kutularının dönüştürülmüş sınırlarıdır; dolu polygon alanı değildir. 393 sahnesi önceki baseline ile aynı giriş bölümü; diğer dört sahne önceki baseline ile aynı yoğun üretim bölümü/alanıdır. Farklı bölüm geometrilerinin yük boyutları birbirleriyle karşılaştırılmaz. Eski yoğun sahnelerin yük başına RenderBox arşivi olmadığı için eski konteyner ölçüsü uydurulmadı; eski/yeni arena ölçümleri ve yeni yük ölçümleri ayrı sunulur.

393×852 ve 430×932 görüntüleri **piksel olarak birebir aynı**. Küçük ekranlardaki bilinçli farklar yalnızca başlık/panorama ve bundan etkilenen arena projeksiyonu bölgesindedir; eski PNG'ler yeni PNG'lerle değiştirilmedi. Tablet 768×1024 ve yatay 1024×768 gerçek render ve erişim kontrolleri geçti; tablet için eski piksel baseline olmadığı için birebir piksel eşitliği iddia edilmez.

### Görsel kanıt ve yoğun sahneler

Tüm bağlantılar gerçek Flutter `RepaintBoundary` PNG'leridir; görseller gerçekten açıldı. Normal ekranlar:

| 320×568                                                        | 360×640                                                        | 375×667                                                        | 393×852                                                        | 430×932                                                        |
| -------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------------- |
| [Görsel](../../build/rework-04d-2/screenshots/compact-320.png) | [Görsel](../../build/rework-04d-2/screenshots/compact-360.png) | [Görsel](../../build/rework-04d-2/screenshots/compact-375.png) | [Görsel](../../build/rework-04d-2/screenshots/compact-393.png) | [Görsel](../../build/rework-04d-2/screenshots/compact-430.png) |

- [Yoğun ve katmanlı üretim sahnesi](../../build/rework-04d-2/screenshots/compact-320.png): yedi görünür yük.
- [Cargo Balance / T04](../../build/rework-04d-2/screenshots/compact-dense-T04-1x.png), [ölçek 2](../../build/rework-04d-2/screenshots/compact-dense-T04-2x.png).
- [Yoğun T02](../../build/rework-04d-2/screenshots/compact-dense-T02-1x.png), [ölçek 2](../../build/rework-04d-2/screenshots/compact-dense-T02-2x.png).
- [Yoğun T06 ve gerçek aktarım oku](../../build/rework-04d-2/screenshots/compact-dense-T06-1x.png), [ölçek 2](../../build/rework-04d-2/screenshots/compact-dense-T06-2x.png).
- [Yoğun depo hedefi / T05](../../build/rework-04d-2/screenshots/compact-dense-T05-1x.png), [ölçek 2](../../build/rework-04d-2/screenshots/compact-dense-T05-2x.png).
- [Tablet](../../build/rework-04d-2/screenshots/compact-768.png), [yatay tablet](../../build/rework-04d-2/screenshots/compact-1024.png).

Aktif öğretici sahneleri gerçekten en az altı render edilen yük ve katman 3 dahil örtüşme ilişkileri gerektirir. Arayıcı kuyruktaki henüz görünmeyen yükleri yoğunluk kanıtı saymaz. T02/T04/T05 üretim bölüm 3, T06 üretim bölüm 13 fırsatlarından bulunur; öğretici koduna bölüm sırası eklenmez. T02 sahnesinde tek uygun hedefe otomatik gönderme gerçek mevcut davranıştır: aktif kart görseli seçimden önce alınır; dokunuş sonrasında ilgili yükün gerçek `cargoMoved` olayı ve öğreticinin tamamlanması doğrulanır.

Ortak ikonlu kart yeniden tasarlanmadı; yerleşimi değişen gerçek kontrol/yük kutularını yeniden okur. Yoğun T02/T06/T04/T05 sahnelerinde TR/EN × ölçek 1/2, hedefe dokunma, seçili yükün açıkta kalması, bilgi/pause/gemiler/A-B/depo/alt düğmelerle çakışmama ve 44×44 Geç/Kapat kontrolleri doğrulandı. Boşluk daraldığında kart içi kaydırılabilir şerit kullanılır; arena öğretici için daraltılmaz. Bilgi popup aç/kapat ve pause/resume tüm yedi pasif viewport'ta gerçek kontrollerle doğrulandı.

### Güncel kalite kapısı

- İlk hedefli tutorial/04A/04B koşusu: **138 başarılı**, `compact-initial.log`.
- Responsive, uzun başlık ve gerçek polygon/etkileşim koşusu: **52 başarılı**, `compact-responsive-polygon.log`.
- Yeni kompakt politika + yedi gerçek viewport + 16 yoğun öğretici senaryosu: **24 başarılı**, `compact-targeted-final.log`. Aynı sahnelerin PNG üretimli koşusu da **24 başarılı**, `compact-scenes-final.log`.
- Analyze: **sorun yok**, `compact-analyze-final.log`.
- Format: **19 Dart dosyası, 0 değişiklik**, `compact-format-final.log`.
- Core/asset/dependency hash: **75 / 711 / 2 dosyada sıfır fark**, [kayıt](../../build/rework-04d-2/compact-integrity.json).
- İzinli **tek nihai tam koşu: 1222 başarılı, 20 mevcut skip, 0 başarısız**, exit 0; 3 dakika 9 saniye (`compact-full-regression.log`). Font ortamı başlamadan doğrulandı ve aynı terminalden aktarıldı: [oturum kaydı](../../build/rework-04d-2/compact-test-environment.txt). Önceki font kaynaklı 9 hata bu doğru ortamlı tam koşuda tekrarlanmadı. Yeni skip yoktur.
- Son `git diff --check` temiz; UTF-8 ve raporun yerel dosya bağlantıları doğrulandı. Commit/push yapılmadı.

Bu devam adımında eklenen dosyalar `gameplay_viewport_policy.dart` ve `compact_gameplay_widget_test.dart`tır. `dense_harbor_screen.dart` politikayı başlığa aktarır; `step01_information_depot.dart` yalnızca kompakt dalı ekler. Eski 04A/04D testlerindeki küçük ekranın 92 px panorama beklentisi yeni kullanıcı kararına göre 48 px kompakt başlık alt sınırına güncellendi; etkileşim, polygon ve dokunma güvenliği beklentileri korunur. `final_responsive_header_test.dart` kompakt uzun adları ve bilginin başlık yanındaki konumunu doğrular. Önceki yerel 04D-2 çalışması korunur. Yeni skip, asset, font, dependency, ekonomi/kayıt/Core değişikliği yoktur. Portrait politikası korunur; Chrome/JDK araştırması yapılmadı. T09 için hak veya üretim sahnesi uydurulmadı.

## Önceki UI polish — tarihsel kayıt

Bu bölüm son UI düzenlemesini, aşağıdaki eski test günlükleri ise önceki kapanışın geçmişini anlatır. Mimari, kayıt, T01–T10 tetikleyicileri ve oyun mekanikleri yeniden uygulanmadı. Bu devam adımındaki üretim değişiklikleri ortak overlay, öğretici metinleri ve yardım listesinin mekanik adlarını kullanmasıyla sınırlıdır.

Ortak kartta lacivert–turkuaz geçiş, ince altın kenar, mevcut Material vektör ikonları, turkuaz mekanik etiketi ve belirgin altın eylem başlığı kullanılır. Yeni raster, font, animasyon veya bağımlılık yoktur. T02 ve T06 metni gerçek seçim durumuna göre değişir: seçimden önce yükü seçmeyi, seçimden sonra uygun gemiye/yeşil aktarım okuna dokunmayı anlatır. Açıklamalar kısaltıldı. Geç/Kapat callback ve kalıcı kayıt davranışı korunur; açıklayıcı tooltip/erişilebilir adları sırasıyla bu öğreticiyi atlama ve bu oyun için öğreticileri kapatma işlevini belirtir. İki kontrol de en az 44×44'tür.

Yerleşim gerçek render kutularından boş dikdörtgenler çıkarır. Profil/para/logo/ayar satırı, bilgi, yardım/checkpoint menüleri, liman başlığı, pause, bütün gemi bandı, **hedef kontrolün yanında seçili yükün kendisi**, dikey A/B paneli, dönüşüm, Bekle/İleri/İptal, depo ve alt kontroller korunur. Vurgu gerçek polygon/projeksiyondan okunur; oyun hit-test alanına katılmaz.

Normal kart en fazla 328 px genişlik ve 180 px yükseklik kullanır; içeriği daha kısaysa küçülür. Dar boşluklarda eylemi önceleyen kaydırılabilir şerit kullanılır. En sıkışık T08/320×568/ölçek 2 durumunda dekoratif ayırma payı kaldırılarak mevcut 45 px boşluk kullanılır; 44×44 eylemler korunur. Tam açıklamaya kart içinde kaydırılarak ulaşılması ayrıca test edildi. Hiç güvenli yer yoksa kart korunan kontrolün üstüne taşınmaz; sonraki uygun geometriyi bekler. Oyun alanına padding, genel scale veya küçültme uygulanmaz.

### İstenen seçili T02/T06 görselleri

| Ekran   | T02 — gerçek gemi hedefi                                         | T06 — gerçek aktarım hedefi                                      |
| ------- | ---------------------------------------------------------------- | ---------------------------------------------------------------- |
| 320×568 | [T02](../../build/rework-04d-2/screenshots/T02-selected-320.png) | [T06](../../build/rework-04d-2/screenshots/T06-selected-320.png) |
| 393×852 | [T02](../../build/rework-04d-2/screenshots/T02-selected-393.png) | [T06](../../build/rework-04d-2/screenshots/T06-selected-393.png) |

T01–T10'un aşağıdaki bağlantılardaki Flutter PNG'leri güncellendi ve gerçekten açıldı. Ek kanıtlar: [320×568 TR ölçek 2](../../build/rework-04d-2/screenshots/small-tr-2x.png), [en dar T08 şeridi](../../build/rework-04d-2/screenshots/T08-small-tr-2x.png). `scenes.json` güncel görsellerde kart ve gerçek yük render sınırlarını da içerir. T09 görüntüsü geliştirme sahnesidir.

### T09 üretim içerik taraması

Mevcut release routing ile 28 Journey bölümünün tamamı incelendi: tümünde `undoLimit: 0`. Mevcut üretim Endless yapılandırması da `undoLimit: 0`; advanced Endless doğrulayıcısı farklı Undo politikasını kabul etmiyor. Uygun gerçek üretim Journey hamlesi bulunursa onu kullanacak test sahnesi arayıcısı eklendi; mevcut içerikte sonuç yoktur. [Gerçek tarama kaydı](../../build/rework-04d-2/production-undo-audit.json).

Yapay hak, değiştirilmiş bölüm veya uydurma eski oyuncu kaydı üretilmedi. Dolayısıyla T09 için üretim görseli iddia edilmiyor. Mevcut `dense-medium` geliştirme sahnesindeki gerçek hamle/Undo görseli bu etiketle korunup ortak kart görünümüyle güncellendi. Mevcut oyuncuların farklı eski kayıtlarından yeni bir üretim sahnesi doğrulanmadı.

### Son kalite kapısı

- Hedefli tutorial koşusu: **133 başarılı, 0 skip, 0 başarısız** (`ui-polish-targeted-complete.log`; 20 uygulama + 113 widget testi).
- En dar T08 şeridinin kaydırma ve 44×44 kontrolü: **1 başarılı** (`ui-polish-strip-scroll.log`).
- Son ağaçta pasif öğretici: **5 başarılı** (`ui-polish-inactive-final.log`); beş baseline PNG ile piksel farkı sıfır (`ui-polish-inactive-pixels.json`). Ölçüler aşağıdaki tabloda değişmemiştir.
- İzin verilen **tek nihai tam regresyon: 1189 başarılı, 20 mevcut skip, 9 başarısız**, exit 1 (`ui-polish-full-regression.log`). **Tam paket temiz PASS değildir.**
- Hataların bulunduğu dört dosyada doğru font ortamıyla hedefli kapanış: **75 başarılı, 0 skip, 0 başarısız** — `ui-polish-font-closure.log` (25) ve `ui-polish-font-closure-extra.log` (50), exit 0.
- Son `flutter analyze --no-pub`: **sorun yok**, exit 0 (`ui-polish-analyze-final.log`).
- Değişen 14 Dart dosyasında `dart format --output=none --set-exit-if-changed`: **0 değişiklik**, exit 0 (`ui-polish-format.log`). `git diff --check` temizdir.
- SHA-256: **75 Core, 711 asset ve 2 bağımlılık dosyasında sıfır fark** (`ui-polish-integrity.json`). Yeni asset/dependency yoktur. Türkçe UTF-8 ve rapordaki yerel dosya bağlantıları doğrulandı.

**Nihai tam koşunun ortam hatası:** Tam koşuyu başlatan terminal komutuna `PROTOTYPE_FONT_DIR` aktarılmadı. Mevcut görsel testlerin `journey_widget_test.fonts` yardımcısı bu değişken yokken font yüklemez; testler gerçek Roboto yerine Ahem metrikleriyle çalıştı. Bu oturum eksikliğini üretim UI değişikliğiyle telafi etmedim. Hatalar:

- `rework_04a_test.dart`: 320×568 / ölçek 2, alt düğme hit-test'i.
- `rework_04b_test.dart`: 320×568 / ölçek 2, 53 px taşma.
- `transformation_mobile_test.dart`: 320×568 EN birleşik sahne, 66 px taşma.
- `ui_refinement_03_gameplay_test.dart`: altı dönüşüm erişim senaryosu (320×568 TR/EN, 375×667 EN, 393×852 EN, 852×393 TR/EN; ölçek 2).

Aynı dört dosyanın tamamı, yalnızca terminal oturumunda `$env:PROTOTYPE_FONT_DIR='C:/dev/flutter/bin/cache/artifacts/material_fonts'` verilerek yeniden çalıştırıldı; 75 test geçti. Bunlar öğreticinin etkinleştirilmediği mevcut gameplay/dönüşüm testleridir. Hata için üretim dosyası, test beklentisi, font asseti veya dependency değiştirilmedi. O aşamada doğru ortamlı tam koşu yapılmamıştı. Sonraki kompakt yerleşim talimatıyla ayrıca izin verilen tek tam koşu artık 1222/20/0 olarak tamamlandı; güncel kalite kapısı üsttedir.

Ara UI denemelerindeki T08 küçük ekran hatası boşluk hesabı ve kompakt şeritle giderildi. İlgili başarısız/kesilmiş günlükler saklandı; başarı olarak sayılmadı. Onaylanmış gameplay, Core, asset, bağımlılık, telefon portrait politikası ve polygon seçimi korunur. Chrome/Android JDK araştırması, yeni platform build'i, commit veya push yapılmadı.

Yerel çalışma korundu; görev yeniden uygulanmadı. Reset, restore, checkout, commit veya push yapılmadı. Onaylanan gameplay tasarımı, Core, assetler ve bağımlılıklar değiştirilmedi. 04D-2 dışında geliştirme yapılmadı.

## Uygulama ve kayıt

Mevcut `TutorialController`, `TutorialProgress`, oyuncu sahibi/epoch kontrolü ve uygulamanın kayıt kuyruğu genişletildi. Ayrı bir tutorial kayıt sistemi kurulmadı. Journey ve Endless aynı oyuncunun `tutorials.contextual` belgesini kullanıyor (`schema: 1`, T01–T10 ilerlemesi). Mevcut altı rehber, eski kayıt alanları ve bilinmeyen belge alanları korunuyor. Core tutorial enum veya kayıt şeması değiştirilmedi.

Öğretici, gerçek `HarborSession` olaylarını ve `HarborSelectionController` seçimini izler; oyun komutu, sahte başarı, ödül veya hamle üretmez. Reddedilen komut, eski sürümlü seçim ve emekliye ayrılan hedef tamamlanma sayılmaz. Başarı, aynı oturumun güncel ve uygulanmış Core sonucuyla eşleştirilir. Saat dolmasıyla gelen gerçek kayıp da bu kanala aktarılır; zaman ve kayıp kuralları değiştirilmedi.

Tamamlanma ve atlama kalıcıdır. Normal aktif kart geçicidir; başarıdan önce çıkıldığında sonraki uygun oyunda yeniden gösterilebilir. **Geç**, o öğreticiyi kalıcı atlar; **Kapat**, mevcut öğreticiyi atlar ve mevcut ekran akışında diğer kartları da kapatır. Yardımdaki açık tekrar isteği `inProgress` olarak kaydedilir ve sonraki uygun oyunda gösterilir; `completedOnce` bilgisi silinmez. Tamamlanan/atlanan öğretici açık tekrar isteği olmadan açılmaz. Kayıt hatasında başarı kanıtı bekletilir; hata ve yeniden deneme kontrolü gösterilir. Oyuncu değiştiğinde eski sahibin kuyruğu ve kartı geçersizleşir.

Eski oyuncularda tamamlanan giriş rehberi, mevcut ilerleme veya eksik eski geçmiş T01/T02/T10'u zorlamaz. Eski mekanik rehberinin tamamlanması eşdeğer bağlamsal öğreticiyi otomatik açmaz. Mevcut Yük Seç alternatifi korunur. Pause sırasında kart kaldırılır; resume sonrası uygun olay/hedef tekrar hesaplanır. Ekrandan çıkış dinleyicileri temizler; öğretici dışarıdan sağlanan oyun oturumunu dispose etmez.

## T01–T10 kapsamı

Tüm satırlarda atlama, kapatma ve açık yardım tekrarı yukarıdaki ortak davranışı kullanır. Bölüm numarasıyla sabit tetikleme yoktur.

| Kimlik             | Gerçek uygunluk / hedef                                                                  | Tamamlanma kanıtı                                                         | Görsel                                                                                                                             |
| ------------------ | ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| T01 Yük seçimi     | Seçim yokken erişilebilir gerçek yük                                                     | Güncel, erişilebilir gerçek yük seçimi                                    | [T01](../../build/rework-04d-2/screenshots/T01.png)                                                                                |
| T02 Gemiye yükleme | Core'un gemi hedefi sunduğu yük; seçimden sonra gerçek rıhtım                            | Hedef yükün kabul edilmiş gemiye taşınması                                | [Yük](../../build/rework-04d-2/screenshots/T02.png), [gemi hedefi](../../build/rework-04d-2/screenshots/T02-selected.png)          |
| T03 Katmanlar      | Tek engelleyicisi olan kapalı yükün erişilebilir engelleyicisi                           | `cargoOpened` ve ilgili kapalı yükün erişilebilir hale gelmesi            | [T03](../../build/rework-04d-2/screenshots/T03.png)                                                                                |
| T04 Cargo Balance  | Denge politikası olan gerçek gemiye uygun normal veya bağlı yük                          | Eşleşen taşıma ve `mechanicUsed/cargoBalance`                             | [T04](../../build/rework-04d-2/screenshots/T04.png)                                                                                |
| T05 Ortak depo     | Depo onayı gereken, doğrudan gemi/alan hedefi olmayan yük; ardından depo                 | Gerçek onay ve yükün depoya taşınması                                     | [Yük](../../build/rework-04d-2/screenshots/T05.png), [depo hedefi](../../build/rework-04d-2/screenshots/T05-selected.png)          |
| T06 Alan aktarımı  | Core'un alan hedefi sunduğu yük; ardından gerçek aktarım noktası                         | Eşleşen aktarım veya `mechanicUsed/consequence`                           | [Yük](../../build/rework-04d-2/screenshots/T06.png), [küçük ekran aktarımı](../../build/rework-04d-2/screenshots/T06-selected.png) |
| T07 Bağlı yükler   | Core'un `canMove` verdiği gerçek grup ve uygun dağıtım                                   | İlgili grubun kabul edilmiş taşıması ve `mechanicUsed/linkedCargo`        | [T07](../../build/rework-04d-2/screenshots/T07.png)                                                                                |
| T08 Future Move    | Gerçek bekleyen hareket ve `canWait`; Bekle kontrolü                                     | Kabul edilmiş `WaitFutureMove`, önceki bekleyen hareket ve tur ilerlemesi | [T08](../../build/rework-04d-2/screenshots/T08.png)                                                                                |
| T09 Geri al        | Gerçek `canUndo`; mevcut Geri al kontrolü                                                | `undoCompleted`                                                           | [T09](../../build/rework-04d-2/screenshots/T09.png)                                                                                |
| T10 Sonuç          | En az bir gerçek hamleden sonra hedefe yakınlık, ≤3 kalan hamle, ≤30 sn veya açık tekrar | Gerçek `gameWon` / `gameLost`; hamle ve saat kaybı ayrıca test edildi     | [T10](../../build/rework-04d-2/screenshots/T10.png)                                                                                |

Üretim kampanyası taramasında ilk uygun sahneler: T01/T02/T03/T06 ilk bölüm, T05 ikinci bölüm, T04/T07 üçüncü bölüm. Bunlar gözlem sonucudur; kodda bölüm sırasına bağlanmaz. Ayrıntı: [first-opportunities.json](../../build/rework-04d-2/first-opportunities.json).

## Gerçek Flutter görselleri ve dokunma güvenliği

PNG'ler gerçek Flutter widget ağacı, gerçek oyun durumları, assetler ve `RepaintBoundary.toImage` ile üretildi; HTML/AI maket kullanılmadı. Geçerli önceki görseller yeniden üretilmedi. Hatalı eski kart görselleri düzeltildi; eksik seçili gemi/depo/aktarım sahneleri eklendi. Görseller gerçekten açılarak incelendi. [Sahne metadatası](../../build/rework-04d-2/scenes.json) gerçek configuration, alan, ekran boyutu ve hamle/bekleyen hareket sayılarını içerir.

T01–T08 ve T10 görselleri gerçek üretim Journey konfigürasyonlarıdır. T08 gerçek kabul edilmiş planlama sonrasında bir bekleyen hareket içerir. **T09 görseli üretim bölümü değildir:** gerçek undo hakkı olan mevcut `dense-medium` geliştirme sahnesinde, gerçek hamleden sonra alınmıştır. T09'un yayın kampanyasında uygun bir sahnesi görselle doğrulanmadı; geliştirme sahnesindeki gerçek undo olayı ve kalıcılığı test edildi.

Kart hedef yükü, hedef kontrolü, bütün gemi bandını, pause, depo/Yük Seç alanını ve varsa yardım menüsünü kapatmaz. Altın vurgu `IgnorePointer` ile çizilir; oyun hit polygonları, katmanları ve fiziksel boyutları değiştirilmez. Kart metni gerekirse kendi içinde kayar; Geç/Kapat hedefleri en az 44×44 mantıksal pikseldir. Küçük A/B paneli kaydırıldığında vurgu görünür aktarım kontrolünü takip eder; kontrol görünmüyorsa panel gösterilir. [320×568 TR, metin ölçeği 2](../../build/rework-04d-2/screenshots/small-tr-2x.png).

Responsive matris: 320×568, 360×640, 375×667, 393×852, 430×932 ve 768×1024; TR/EN, ölçek 1/2. T01 için 24 doğrudan dokunma senaryosu; T01–T10 için 320×568 ve 393×852'de 80 aktif kart senaryosu. Gerçek seçme→gemi, seçme→depo onayı ve seçme→kaydırılmış aktarım eylemleri ayrıca çalıştırıldı. Aktif pause/resume, çıkış, Yardım üzerinden tekrar açma ve tamamlandıktan sonra kaybolma doğrulandı. [Tamamlanma sonrası](../../build/rework-04d-2/screenshots/after-complete.png), [kapatma sonrası](../../build/rework-04d-2/screenshots/after-close.png).

Öğretici özelliği açık ancak bütün öğreticiler tamamlanmışken beş Flutter görüntüsü baseline ile piksel bazında aynıdır. [Piksel karşılaştırması](../../build/rework-04d-2/inactive-pixel-comparison.json), [ölçümler](../../build/rework-04d-2/inactive-arena-metrics.json).

| Ekran   | Kontrol merkezi kutusu yüksekliği | Gemi bandı | Arena genişlik×yükseklik | Baseline farkı |
| ------- | --------------------------------: | ---------: | -----------------------: | -------------: |
| 320×568 |                                92 |         88 |                  264×139 |       0 piksel |
| 360×640 |                                92 |        100 |                  296×185 |       0 piksel |
| 375×667 |                                92 |        100 |                  311×212 |       0 piksel |
| 393×852 |                               128 |        126 |                  317×385 |       0 piksel |
| 430×932 |                               128 |        126 |                  354×409 |       0 piksel |

Bu görev responsive tasarımı yeniden düzenlemedi; arena alanındaki değişim beş boyutta da 0 px² / %0'dır. Kaldırılan metrik paneli, tren/ray, kamera ve parmak kontrolleri geri eklenmedi. Telefon portrait politikası ve tablet/web yön davranışı değiştirilmedi.

## Önceki test sonuçları ve regresyon kapanışı

Ham günlükler `build/rework-04d-2/` altında korunur. Ara deneme hataları nihai başarı olarak gösterilmez; kullanım limitiyle kesilen `targeted-second.log` tamamlanmış koşu değildir.

| Kontrol                                       | Gerçek sonuç / günlük                                                          |
| --------------------------------------------- | ------------------------------------------------------------------------------ |
| İlk tamamlanan aktif widget matrisi           | 105 başarılı — `continuation-widgets.log`                                      |
| Pause/çıkış ve yardım tekrarı ekleri          | 2 başarılı — `lifecycle-help.log`                                              |
| Seçili kontrol eylemleri                      | 3 başarılı — `selected-actions.log`                                            |
| Öğretici pasif beş ekran                      | 5 başarılı — `inactive-render-final.log`; bütün pikseller eşit                 |
| **Tek tam regresyon** `flutter test --no-pub` | **1190 başarılı, 20 mevcut skip, 2 başarısız** — `full-regression.log`, exit 1 |
| Düzeltme sonrası hedefli kapanış              | **160 başarılı, 13 mevcut skip, 0 başarısız** — `closure-targeted.log`, exit 0 |
| Son `flutter analyze --no-pub`                | Sorun yok — `analyze-closure.log`, exit 0                                      |
| Değişen 14 Dart dosyasında format kontrolü    | 14 dosya, 0 değişiklik — `format-closure.log`, exit 0                          |
| `git diff --check`                            | Temiz, exit 0; Git'in CRLF→LF bilgilendirmeleri whitespace hatası değildir     |

Tam koşudaki iki hata ve minimum düzeltmeleri:

1. `endless_physical_widget_test.dart`: `Select cargo` metni hem düğmede hem yeni öğretici başlığında bulundu. Test gerçek mevcut `gameplay-cargo-picker` anahtarını kullanacak şekilde kesinleştirildi; eylem/başarı beklentileri değiştirilmedi.
2. `player_progression_widget_test.dart`: kart `assistance-menu` kontrolünü kapattı. Gerçek yardım düğmesi kutusu kartın kaçındığı bölgelere eklendi. Üretim yardım satın alma/onay/ücretsiz hak beklentileri değiştirilmedi ve ilgili test geçti.

Son incelemede ayrıca saat güncellemesinin Core sonucunu öğreticiye yayımlamadığı görüldü. `HarborSession.pulseTime` uygulanmış sonucu ve komut türünü mevcut salt okunur kanala aktarır. Gerçek saat dolmasıyla T10 tamamlanması ve oyuncu ödül verisinin değişmemesi için bir test eklendi; geçti.

Önceki kapanış koşusunun dosyaları: `contextual_tutorial_test.dart` (o aşamada 19 test), `contextual_tutorial_widget_test.dart` (o aşamada 109 test), `endless_physical_widget_test.dart`, `player_progression_widget_test.dart`, `journey_progress_test.dart`, `final_integration_test.dart`, `journey_widget_test.dart`, `pro04_visual_test.dart`. Böylece iki regresyonun dosyaları ve saat kanalını kullanan mevcut testler tekrar doğrulanmıştı. O aşamadaki talimat gereği ikinci tam koşu yapılmamıştı. Bu devam görevi için kullanıcı son ağaçta bir nihai tam koşuya ayrıca izin verdi; güncel sonuç üstteki kalite kapısındadır. Yeni skip eklenmedi; eski beklentiler gevşetilmedi.

## Değişen dosyalar ve bütünlük

- `application/harbor_session.dart`: gerçek komut/saat sonucunun sunum kanıtı.
- `application/player_feature_data.dart`: mevcut oyuncu tutorial belgesinin geriye uyumlu genişletilmesi.
- `application/tutorial_controller.dart`, yeni `application/contextual_tutorials.dart`: mevcut kontrolcünün olay temelli uzmanlaşması.
- `presentation/prototype/dense_harbor_screen.dart`, `prototype_l10n.dart`: geçici overlay, yaşam döngüsü, TR/EN metinleri ve yalnızca anahtarlar.
- `presentation/screens/journey_screens.dart`, `endless_screens.dart`: canlı öğreticiyi etkinleştirme.
- `presentation/widgets/tutorial_help_section.dart`, yeni `contextual_tutorial_overlay.dart`: mevcut yardımda tekrar ve geçici kart/vurgu.
- Yeni `test/contextual_tutorial_test.dart`, `contextual_tutorial_widget_test.dart`: gerçek durum/olay, kayıt ve etkileşim testleri.
- `test/rework_04d_1_test.dart`: eski görselleri bozmadan pasif öğretici piksel doğrulaması.
- `test/endless_physical_widget_test.dart`: aynı isimli metin yerine gerçek düğme anahtarı.
- Bu rapor. Flutter PNG ve günlükleri izlenmeyen mevcut `build/` alanındadır; yeni oyun asseti değildir.

Baseline SHA-256 karşılaştırmasında **75 Core kaynak dosyası, 711 asset ve 2 bağımlılık manifest/kilit dosyası: sıfır fark**. [Son bütünlük kaydı](../../build/rework-04d-2/integrity-final.json). Core algoritmaları, oyun geometrisi, gemiler, konteyner sprite'ları, polygonlar, ekonomi/kayıt temelleri ve native yön politikası korunmuştur. UTF-8 raporda Türkçe karakterler doğrulandı.

Performans: oyun/seçim/değişiklik olaylarına bağlı tek kontrolcü ve yalnızca aktifken bir overlay vardır. Sürekli polling, yeni timer veya dependency yoktur. Hedef geometrisi yalnızca cue/kamera/ekran/kaydırma değişikliklerinde post-frame hesaplanır; highlight oyun hit-test'ine katılmaz. Cihaz üzerinde frame süresi veya bellek benchmark'ı yapılmadı; sayısal performans kazanımı iddia edilmiyor.

## Açık doğrulama sınırları

- Önceki font ortamı eksikliği bu devam görevindeki doğru ortamlı 1222/20/0 tam koşuyla kapatıldı. Eski başarısız günlükler tarihsel kanıt olarak korunur.
- T09'un yayın Journey bölümündeki görsel kanıtı yoktur; mevcut geliştirme sahnesi açıkça etiketlendi.
- Fiziksel cihazda dokunma/ekran okuyucu, işletim sistemi tarafından süreç öldürme ve yeniden başlatma testi yapılmadı. Kalıcılık yerel store'u yeniden yükleyen testlerle doğrulandı.
- Chrome CanvasKit ve Android JDK sorunları yeniden araştırılmadı; bu görev için yeni web/Android/iOS build başarısı iddia edilmez.

Çalışma kullanıcı incelemesine bırakıldı; commit/push yapılmadı.
