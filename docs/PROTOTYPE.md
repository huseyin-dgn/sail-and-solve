# PRO-01 — İlk oynanabilir liman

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
