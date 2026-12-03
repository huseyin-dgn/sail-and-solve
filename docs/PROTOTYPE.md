# Oynanabilir liman prototipleri

## GC-16 / GC-17 / GC-17S update (2026-12-03)

Endless Start now reaches New/Continue and shared fixed-camera gameplay with save/end controls. Development assistance is explicit; Journey star text/semantics expose real data for a later visual patch. No new graphics were generated.

See [technical handoff](GC16_GC17_GC17S.md) for contracts, acceptance evidence, persistence growth limits and open decisions. This update supersedes older availability statements below.

## GC-15 ? How to play the development Journey

Continue as guest, choose Play ? Journey ? level selection, open the first port
and start its first unlocked level. The existing route art and chapter cards now
show real port completion and locks. The banner identifies development content.
A genuine win saves completed results locally and enables Next; repeat until all
eight development levels complete. Later levels include authored Future Move,
Consequence, Linked Cargo, Cargo Balance and Transformation; the final level uses
all five. Existing development preview entries remain separate from campaign saves.

HUD shows actual level, move/root progress and the optional starter timer. Pause
provides resume, fresh restart, settings and confirmed return. The starter's
checkpoint menu can capture and restore an authorized snapshot twice; spent time
is retained. Win/loss panels report actual outcomes; loss permits restart, save
failure permits retry and blocks next until success. Leaving unfinished or unsaved
play warns that it will not be restored. Only completed results reload at launch.
Resetting profile does not attach old progress to the new ID. No cloud account,
production difficulty curve or physical-device performance claim is included.

Responsive widget coverage uses 320?568, 393?852, 430?932, 768?1024 and 1440?900,
English/Turkish, text scale 1.5, SafeArea and reduced motion. Captures are ignored
local artifacts under apps/mobile/build/gc15. APK location and final checks are in
TEST_STRATEGY.md. GC-16 is not started.

## GC-14 - Transformation development experience

The pause panel offers GC-14 Transformation and GC-14 All mechanics. Both use
24 roots in the existing medium irregular arena with three global docks. Raw cargo
cannot match ready-only ships until the authored recipes run. Start with Merge
(wagon 0, items 0 and 3), Split (wagon 1, item 3), then Convert (wagon 2, item 0).
The combined profile selects area A for Merge/Split and area B for Convert.

A small station panel shows remaining rights and the real bounded output bay.
Tap a valid cargo or drag it to the highlighted station; choose additional inputs
when required, inspect outputs and confirm. Cancel leaves ownership/rights intact.
Output cargo can be dragged to ships normally. The station never acts as a free
staging depot. The selection dialog is scrollable and stale session/version/area
selections cannot commit.

Merge animates committed inputs toward the station then its single output; Split
shows every output; Convert switches to the committed new appearance. Sprites come
from existing artwork. Animation completion only releases input gating, never
executes another transformation. Reduced motion settles immediately; restart drops
old visuals without affecting the new session.

The authored walkthrough ships red-a/red-b, blue-a/blue-b, then gold-a/gold-b with
existing FIFO arrivals. Combined area crossings use only existing holding routes;
station outputs keep their own area and use reachable docks. An ordinary blue load
exercises Future Move and balance reservations; raw linked members transform as a
complete group. Both profiles ship all live descendants and complete all 24 roots.

## GC-13B.2 - Playable Cargo Balance profiles

The pause panel offers GC-13 Cargo balance and GC-13 Combined. Each has 24 cargo
in the existing dense, irregular medium arena and three global ship docks. The
combined profile adds Consequence reachability, Linked Cargo, and Future Move.
Both have authored walkthroughs verified with real central GameEngine commands.

Example order-dependent recovery for red-a (wagon/item coordinates):
load (0,0), (1,0), (0,3), (1,3). This fills the ship but leaves it unbalanced.
Retrieve (1,0) to the depot and reload it; then retrieve (1,3) and reload it.
The second reload satisfies the explicitly authored tolerances, red-a departs,
and FIFO brings gold-a with clean balance state. The successful walkthrough
loads (0,0), (0,3), (1,0), (1,3) instead, requiring no retrieval.

Weight badges occupy the lower-right corner, separate from the lower-left lock
and upper group/clock badges. Tiny ship axis summaries use arrows and accessible
text/tooltips; tapping the manifest shows actual weights/tolerances and reserved
effects. Drag forecasts use Core data; ambiguous group distributions are chosen
through the existing dialog. No manual ship placement is offered.

Hull tilt transforms hull plus cargo together, with fixed dock hit testing,
small reserved visual padding, smooth transitions, and zero tilt for reduced
motion. Normal levels retain their original presentation. Generated responsive
captures live in ignored build/gc13; no new sprite assets are created.

## GC-12 — Linked Cargo ve atomik grup transferi

Duraklatma panelindeki GC-12 geliştirme seçimi orta arenanın mevcut 24 yük/yerleşimini kullanır. linked-red anlık iki üye, linked-blue ortak iki tur gecikmeli iki üyedir; renk/kategori ve 1 hamle/1 tur açık fixture verisidir. Mavi grup başlangıçta engellidir. Consequence varyantı aynı yükleri alan erişimiyle çözer. Üç üyeli ve diğer uç durumlar küçük Core fixture'larında kapsanır.

Üyeler arasında bağlantı, numaralı grup rozeti ve ortak vurgulama vardır. Tap ve drag aynı tam dağılımları kullanır; drop sürüklenen üyenin hedefini sabitler, kalan dağılım seçilir. İptalde hiçbir üye taşınmaz. Her pending üye ortak vade/kilit gösterir. Gerçek transfer kayıtlarındaki tüm üyeler eşzamanlı çizilir. Onaylı giriş/kayıt/menü/Journey/bölüm seçimi/ayarlar/rehber ekranları değiştirilmez.

Gecikmeli tamamlanma kendi tüm rezervasyonlarını birlikte serbest bırakıp aynı atomik executor ile yeniden doğrular. Başarı/ret tek operasyon durumu ve tek ortak flow sonucudur. İptal bütün kilit/rezervasyonları bir kez kaldırır. Bekleyen işlemde GC-10 undo/checkpoint engeli, ayrılma sonrası undo engeli korunur; izin verilen anlık undo bütün grubu tek snapshot ile döndürür. Yasal hamleler üyeleri tekil saymaz; eksik politika yanlış deadlock üretmez.

## GC-11 — Oynanabilir Consequence örneği

Arena duraklatma panelindeki GC-11 • Geliştirme, mevcut orta yoğun arenanın 24
yükünü iki gerçek trene ayırır. Alan A/B düğmeleri yalnız bu örnekte görünür;
kamera ilgili authored yerleşimi çerçeveler. Ulaşılamayan global gemiler soluktur.
Bağlantı yönü görünür, geçerli sürükleme hedefi vurgulanır. Aktarılan yükler alan B
seçildiğinde gerçek transfer noktası şeridinde görünür ve oradan sürüklenebilir.
Tap seçim alternatifi açık alan/hedef seçenekleri sunar. Depo ortak/ayrı etiketi
ve mevcut Future Move saat/kilit/bekleme kontrolleri kullanılır.

Varsayılan örnek çift yön, ortak depo, açık any çıkarma, 1 hamle/1 tur geçiş ve
çıkarma ile GC-10'u birlikte gösterir. Yalnız test fixture'ı olan 100 hamle/iki
iptal değerleri üretim politikası değildir. Varyantlar tek yön/ortak/Future Move,
çift yön/ayrı ve doğrudan gemi geçişini aynı cargo/yerleşimle doğrular. Tek yönlü
varyantta B tüm üç gemi noktasına erişebilir; diğer örneklerde A→a/b, B→b/c.

Çözüm kanıtı authored walkthrough'u kullanır: erişilemeyen hedef için geçerli
bağlantıdan aktar, holding yükünü hedef gemiye gönder; kaynakta pending engel
varsa en yakın vadeye bekle. Her varyant 24 yükü gerçek ayrılmış manifestlere
ulaştırır ve tek gameWon üretir. Normal PRO-01/02 ve GC-10 örnekleri değişmez.
Yeni grafik, üretim içeriği veya kalıcı oyun kaydı eklenmedi.

## GC-10 — Future Move geliştirme örneği

Arena duraklatma panelindeki GC-10 • Geliştirme seçimi ayrı deterministik orta
arena örneğini açar; üretim bölüm listesi değişmez. 24 yükün üçünde 3/1/4 tur
gecikme; en fazla üç bekleyen, iki iptal ve 100 hamle yalnız örnek verisidir.
İptalin hamle maliyeti örnekte açıkça true'dur.

Saat başlangıç gecikmesini, kilitli saat kalan turu gösterir. Gemi doluluğu
“gerçek/toplam (+rezerve)” biçimindedir; erişilebilir etiket kapasite ve ağırlık
rezervasyonunu da içerir. Bir tur/en yakın vade ve işlem seçerek iptal kontrolleri
yalnız Future Move örneğinde görünür. Bekleyen yük yeniden taşınamaz. Sprite,
liman, giriş ve rehber tasarımları değişmez.

Çözüm kanıtı: ilk gecikmeli kırmızıyı gönder/iptal et; base.walkthrough sırasını
uygula, erişimi beklenen yükte en yakın vadeye kadar bekle. Beş gerçek + bir
rezerve kırmızı birimi varken başka erişilebilir kırmızıyı red-a'ya gönderme
kapasite reddi verir. Sonunda 24 yük ayrılmış gerçek manifestlerdedir; rezervasyon
boştur ve tek gameWon olayı vardır. PRO-01 ve üç PRO-02 çözümü korunur.

## PRO-02 — Tek yoğun arena

Varsayılan giriş artık DenseHarborScreen'dir. Menü → Journey → geliştirme kartı
aynı rotadan açılır; onaylı karşılama, mod, Journey, ayar ve rehber tasarımları
yeniden yazılmaz. PRO-01'in özgün 32 yükü ve ekranı korunur:
pause panelindeki PRO-01 seçeneği veya HarborPrototypeScreen(classic:true).

### Üç geliştirme örneği

| Örnek | Yük / mantıksal vagon | Yapı | Doğrulanmış çözüm |
| --- | --- | --- | --- |
| Basit | 12 / 2 | Tekli, kısa bağımlılık zincirleri | 12 taşıma, 3 gemi ayrılması |
| Orta | 24 / 4 | Dallanan ve paylaşımlı engelleyiciler | 24 taşıma, 6 gemi ayrılması |
| Zor | 36 / 6 | Çoklu blokerli zincirler, dört yükseklik seviyesi ve yönelim farkları | 36 taşıma, 9 gemi ayrılması |

DenseArenaExamples elle belirlenmiş origin/footprint/bağımlılık verileridir;
üretim içerik jeneratörü veya solver değildir. Her iki vagonluk dalgada önce
mercan (0/3), sonra mavi (1/4), sonra altın (2/5) yükler gönderilir. Hedefler
dalga sırasıyla a/b/c gemileridir. Walkthrough gerçek GameEngine komutuyla ve
basit örnekte gerçek sürükleme jestleriyle kazanılmıştır. Her seçim dizisinin
çözülebilir olması iddia edilmez; farklı seçim sırası zorluğun parçasıdır.
Örnek sayıları, footprint ve katmanlar üretim limiti değildir.

### Oynanış

Yükü kısa süre basılı tutup vurgulanan gemiye bırak. Birden fazla uygun gemi
varsa bırakılan gemi açık hedef olur; Core tekrar doğrular. Uygun gemi yoksa
depoya bırakma açık onay ister. İptal/yanlış hedef eski snapshot'ı korur.
Depo yalnız top yükünü çıkarır, gemiden geri taşıma ayrı hakkı tüketir.
Gemiye basılı tutma son yük için kısayoldur; manifestten diğer yükler seçilebilir.

Dokunarak otomatik/çoklu seçim ve üst soldaki erişilebilir yük listesi alternatifi
korunur. Gemiler/depo sabit kalır; arena pan/pinch ve +/- ile yakınlaştırılır.
Overview bütün düzeni gösterir; küçük öğelerde yakınlaştırma veya liste seçimi
kullanılır. Normal oyun bir uzun web sayfası değildir. Pause paneli resume,
restart, menü, üç örnek, klasik ekran ve sıra/depo bilgisini sunar.

### Doğrulama ve sınırlar

Yeni 9 Core ve 46 mobil test: toplam 245 Core / 144 mobil PASS. PRO-01 çözümleri
ve V6 regresyonları korunur. Statik analiz temiz. Altı telefon/tablet/yatay boyut,
büyük yazı, TR/EN, SafeArea, azaltılmış animasyon, çoklu bloker/undo, gerçek jest,
stale hedef, onay/iptal, FIFO, retrieval, terminal ve kurtarma doğrulanır.
Telefon/overview/masaüstü Flutter render'ları incelendi.

Web debug servisi başarıyla derlendi ve HTTP 200 verdi. Gerçek Chrome oynanışı
ve gerçek cihaz doğrulaması yapılmadı. Widget fontları gerçek tarayıcı veya cihaz
tipografisi/performance testi yerine geçmez. Nihai sprite/Blender/ses yoktur.

Vagonlar kaynak olmaya devam eder. Aynı-vagon çoklu engelleyici uygulanmıştır;
vagonlar arası fiziksel bloklama ve ilişkisiz görsel örtüşme desteklenmiş sayılmaz.
Arena bounds doğrulaması bilinçli olarak muhafazakârdır; fizik motoru değildir.
Görsel sıralama/footprint kapasite veya yasal hamle üretmez. Undo özgün metadata
konumuna döner. Ayrılma engeli, checkpoint ekonomisi, son eksik gemi ve diğer açık
Core kararları değişmedi. GC-10–GC-14 başlatılmadı; yeni bağımlılık/SDK/push yoktur.

### Çalıştırma ve Git

```powershell
cd C:\dev\sail-and-solve\apps\mobile
C:\dev\flutter\bin\flutter.bat run -d chrome -t lib/harbor_preview.dart
```

Normal menü akışı için -t seçeneği kaldırılabilir. Örnekler pause panelinden
seçilir. Testler aynı mobil dizinde flutter test; Core dizininde dart test.

Kullanıcı V1–V6.1 kaynak/görselleri commit'e alınmaz. auth ekranındaki yalnız
import sıralaması düzeltmesi %TEMP%/sail-pro02-review/auth-import-order.patch
olarak ayrı tutulur; tasarımı değiştirmez. Çalışma sırasında rehber ekranına
gelen yeni kullanıcı düzenlemesi de geri alınmadan ve commit edilmeden korunur.

## PRO-01 arşivi — hâlâ oynanabilir klasik bölüm

Normal akış: misafir oturumu → Oyna → Journey → bölüm seçimi → geliştirme bölümü.
Üretim rotası, tamamlanma geçmişi, yıldız veya kilit açma uydurulmaz. Endless
başlatılamaz. Karşılama, dört rehber sahnesi ve onaylanmış mod düzeni korunur.

## Geliştirme bölümü

HarborDevelopmentLevel.configuration deterministik 32 konteyner oluşturur:
dört renk, 1/2 kapasite birimi ve 1/3 ağırlık, dört vagon, başlangıçta üç aktif
vagon ve bir bekleyen vagon. Her engellenmiş yükün yalnız bir doğrudan blokeri
vardır. Üç sabit yükleme noktası, sekiz gemi (başlangıçta 3, FIFO'da 5),
5 birim LIFO depo, 3 undo ve 2 ayrı geri taşıma hakkı bulunur. Gemi hedefi
6 birim, ağırlık sınırı 8; örnek hamle sınırı 36'dır. Bunlar üretim limitleri değildir.

Başlangıçta iki mercan gemisi çoklu seçim, tek mavi gemi otomatik hedef sunar.
Altın ve turkuaz yükler mevcut hedeflere göre depo onayı gerektirebilir.
Erişilebilir yük açılması, dolu depo reddi, LIFO, retrieval, undo, ayrılma
engeli, kazanma/kaybetme, pause/resume, restart ve menüye dönüş çalışır.

## Çözülebilirlik kanıtı

test/harbor_session_test.dart içindeki developmentWalkthrough bir arama motoru
değildir; elle yazılmış gerçek komut dizisidir. Önce ilk vagonun küçük altın
yükü depoya gönderilir. İlk iki vagondaki mercan, mavi, altın ve turkuaz yükler
sırasıyla red-a, blue-a, gold-a, teal-a gemilerine gönderilir. Son iki vagon
aynı renk sırasıyla red-b, blue-b, gold-b, teal-b gemilerini tamamlar.
Depoya konmuş altın yük üstten çıkarılır. 33 taşıma, sekiz gemi ayrılması,
dört vagon ayrılması ve bir vagon aktivasyonu sonunda GC-09 won üretir.
Kimlik kümesi her adımda korunur. Aynı dizi widget'lara dokunarak da tamamlanır.

## Tek durum otoritesi ve animasyon

HarborSession yalnız GameEngine/GameQueries bağlayıcısıdır. Gerçek durum bir
GameState'tir. Dialog seçimi oturum/sürüm/kaynak yakalar ve güncel komutla yeniden
doğrulanır. Animasyon boyunca dokunma kilitlenir. Animasyon bitişi yalnız kilidi
açar; konteyner/gemi/vagon veya tur durumunu değiştirmez. Yeniden başlatma yeni
oturum açar; eski dialog ve animasyon callback'leri yeni durumu değiştiremez.

Konteyner yayı, yeni açılan yükün görünümü, boş vagonun kayması ve geminin
ayrılma/yerine gelme çizimleri GameEvent'lerden beslenir. Depo/gemi kuyruğu
gerçek snapshot'tan görüntülenir. Azaltılmış animasyon ve uygulama arka plana
geçerken duraklatma desteklenir. Undo mevcut ayrılma engelini aşamaz.

Sahne ayrı CustomPainter/widget bileşenleridir; tek sabit ekran görseli değildir.
İzometrik yüzlü geçici konteynerler, perspektif rıhtım, stilize gemiler ve vagonlar
nihai grafik yerine prototip çizimleridir. Mobilde dikey rıhtım gezintisi,
geniş ekranda yan yana vagonlar kullanılır. Kabul bilgileri yalnız güvenli oyuncu
projeksiyonundan gelir. Kutu boyutu/renk çizimi bir domain kuralı değildir.

## Doğrulama

33 yeni test ile 93 mobil test PASS. 32 yükün komut ve tam widget çözümü,
tek/çok hedef, yanlış/engelli hamle, depo onayı/iptali/LIFO/kapasite,
retrieval ve ayrı haklar, FIFO/ayrılma/vagon, undo, terminal sonuç, restart,
pause/resume, tekrarlı dokunma, eski seçim ve menüden sonraki callback'ler kapsanır.
320×568, 360×800, 393×852, 430×932, 768×1024 ve 852×393; SafeArea, büyük yazı,
açık klavye, Türkçe/İngilizce ve azaltılmış animasyon doğrulanır.

Genel ve Core dart analyze --fatal-infos temiz. Core kaynağı değiştirilmedi;
GC-09'un 236 Core testine yeni davranış eklenmedi. Mobil entegrasyon testleri
gerçek Core komutlarını kullanır. Rehber/karşılama/rota regresyonları da geçer.

Web-server debug derlemesi yerelde başarıyla çalıştı. Chrome'u otomatik açma ve
görüntü alma eylemi otomatik onay denetimince "blocked by policy" ile reddedildi.
Gerçek Chrome oynanışı ve gerçek cihaz testi yapılmış sayılmaz. Telefon/masaüstü
Flutter widget render'ları incelendi; widget test fontları tarayıcı tipografisinin
yerini tutmaz. Nihai sprite/Blender, ses, Flame sahnesi veya performans benchmark'ı yoktur.

## Çalıştırma

Windows PowerShell, normal uygulama ve menü akışı:

```powershell
cd C:\dev\sail-and-solve\apps\mobile
C:\dev\flutter\bin\flutter.bat run -d chrome
```

Doğrudan geliştirme sahnesi (progresyon/profil uydurulmaz):

```powershell
C:\dev\flutter\bin\flutter.bat run -d chrome -t lib/harbor_preview.dart
```

Testler: aynı dizinde flutter test. Okunabilir yerel QA render'ı için isteğe bağlı
PROTOTYPE_FONT_DIR değişkeni SDK'nin bin/cache/artifacts/material_fonts dizinine
ayarlanabilir; uygulamaya font veya bağımlılık eklenmez.

## Git ve sınırlar

Kullanıcının V1–V5.1 tasarımları, görselleri ve önceden değiştirilmiş dosyaları
commit'e topluca alınmaz. app.dart ve mode_screens.dart için yalnız yeni prototip
import/rota/geliştirme girişi seçilerek index'e uygulanır. Önceden var olan
tasarım değişiklikleri çalışma ağacında kalır.

UI-only import sıralama ve SDK uyumluluk export notları ayrı inceleme patch'inde
tutulur: %TEMP%/sail-pro01-review/ui-fixes.patch. Kullanıcı UI'sına göre prototip
bağlantısı ayrıca prototype-integration.patch içindedir. Bu patch'ler zaten
çalışma ağacına uygulanmış değişiklikleri gösterir; tekrar uygulanmaları gerekmez.
Mevcut tasarımları içerecekleri için ilgili UI dosyaları bütünüyle stage edilmez.

Flame/SDK kararı TECHNOLOGY_STACK.md içindedir. Yeni bağımlılık, SDK değişikliği,
GC-10, solver, çoklu bloker, Future Move veya üretim bölümü eklenmedi.
Checkpoint ekonomisi, son eksik gemi, Endless bitişi, ödül ve kalıcı ilerleme
politikaları Core'daki açık durumunu korur. UI gerçek GC-09 kurtarma/belirsiz/
terminal sonuçlarını kullanır; kurtarma varken kaybetme ekranı açmaz.
