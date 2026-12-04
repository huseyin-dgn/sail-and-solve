# GC-26–GC-28 teslim — 2026-12-04

Üç aşama geliştirme/beta politikalarıyla uygulanmıştır. GC-29 ve nihai grafik tasarımı başlatılmadı. Üretim kampanya sayısı, insan zorluğu, fiyatlar, ödüller ve soundtrack kesinleştirilmedi. Commit/push yapılmadı.

| Ana görev | Sonuç | Kanıt kapsamı |
|---|---|---|
| GC-26 | PASS | 39 aday, bağımsız replay, mobil beta kazanma, içerik/ekonomi araçları. |
| GC-27 | PASS | Deterministik görevler, gerçek settlement/claim, kayıt ve dönem güvenliği. |
| GC-28 | PASS | Gerçek Chrome playback, merkezi audio/haptics ve kalıcı ayarlar; cihaz sınırları aşağıda. |

## GC-26: içerik

`game_content` artık motor dışında sürümlü `ContentPack`, `ContentEntry`, `ContentStarBudget` ve `EndlessWaveProfile` sözleşmelerini taşır. Paket kimliği `journey-beta-v1`, içerik/ekonomi sürümü 1'dir. Seviye kimlikleri `beta-v1/<key>/level` biçimindedir. Paket sürümü ile seviye sürümü ayrıdır. Paket eklemek eski sekiz `journey-development` kimliğini veya kayıtlarını değiştirmez. Yeni paket ayrı bir kampanyadır; profil alanındaki **Beta içerik** bağlantısından açılır. Eski Journey haritası korunmuştur.

Son paket 39 adaydan 39 kabul, 0 ret içerir; cargo aralığı 3–108'dir. Tam fiziksel fingerprint'ler 39 farklı düzen gösterir. Ancak dört `tactical0..3` örneği aynı karar grafiği ailesidir: bunlar dört farklı taktik türü değildir. `content-report.json` bu tekrarı ayrıca listeler; bu gruplama altında 36 topoloji ailesi vardır. Renk/kimlik değişimi yapısal yenilik sayılmaz. Adaylar farklı cargo sayıları, boyutlar, yönelimler, dar/düzensiz alanlar, 1–5 katman, gerçek örtüşme ve vagonlar arası blocker ilişkileri kullanır.

Öğretici başlangıç sırası temel gönderim → birden fazla uygun gemi → boyutlar → fiziksel blocker → çoklu blocker → depo/FIFO → Future → Consequence → Linked → Balance → Transformation → Linked/Future şeklindedir. Sonrasında uzmanlık ve büyük arena adayları gelir. `teachingSequence`, TR/EN açıklama anahtarları ve sertifikadan gelen sıralı gerçek komut adımları gelecekteki öğretici sunuma açıktır. Depo/FIFO örneğinde üstteki mavi yük üç kırmızı geminin yüklerine erişimi kapatır; mavi gemi kuyruktadır. Depo kullanımı gerçek çözüm sertifikasında zorunlu olarak görülür.

Beta dağılımı: 2 temel/boyut, 1 depo/FIFO, 4 taktik, altı mekanik profilinin ikişer örneği (Future, Consequence, Linked, Balance, Transformation, Linked/Future), 16 farklı arena ve 4 büyük arena. Mevcut authored sekiz bölüm ayrıca korunur; bunlar Merge/Split/Convert ve daha geniş birleşim akışlarının regresyon kanıtlarına dahildir. Yeni kurallar veya desteklenmeyen mekanik birleşimleri eklenmedi.

Her aday gerçek `GameEngine` başlangıcı, mevcut fiziksel doğrulama ve gerçek kazanma replay'i gerektirir. Küçük/orta adaylar mevcut solver'ı kullanır. Büyük ordinary adaylar en fazla tanımlı komut/ziyaret/bellek/zaman bütçesinde ileri bir çözüm tanığı oluşturur; bu tanık bağımsız replay olmadan kabul edilmez ve optimal olduğu iddia edilmez. Son 30, 48, 96 ve 108 cargo **generator** örnekleri doğrulandı. Bunlar önceki 96 cargo authored fixture ile aynı örnek değildir. 108 mutlak oyun sınırı değildir; alan geometrisi ve bütçeler sınırlandırıcıdır. Eski `budgetExhausted/unknown` anlamı korunur.

Mobilde solver veya batch generation çalışmaz. Gömülü paket yalnız deterministik aday materialization ve sertifika replay'i yapar. Ara fingerprint'ler kompakt export'ta saklanmayabilir; gerçek komut replay'i bunları üretir, başlangıç/final fingerprint'leri ve gerçek maliyetler tekrar doğrulanır. Bozuk komut, fingerprint, yapı anahtarı veya sürüm reddedilir. Gömülü veri yaklaşık 1.7 MB'dır; yüksek katmanlı içerik için fiziksel cihaz bellek/FPS ölçümü yapılmadı.

Zorluk raporu cargo/kapasite, fiziksel doluluk, başlangıç erişimi, katman ve graph derinliği, çoklu blocker, renk/kategori, yönelim, kabul koşulları, legal action sayısı, çözüm maliyetleri, depo/bekleme/transfer ve taktik örneklerde kanıtlı yanlış dalları içerir. Ölçülmemiş kritik kararlar `null` kalır. Arama süresi insan zorluğu olarak kullanılmaz. Yıldızlar mevcut `JourneyStarPolicy` üzerinden sürümlü, yapılandırılabilir +8/+4 geliştirme toleranslarını kullanır. Hamle/süre/yardım profilleri mevcut `GameConfiguration`, `GenerationConfiguration` ve recipe sözleşmelerinden gelir; beta için zorunlu zaman baskısı getirilmedi.

Ekonomi mevcut `ProgressionPolicy`, `RewardBundle`, wallet ve receipt motorudur. Paket sürümlü ekonomi politikası ve ödül referanslarını taşır; farklı ekonomi sürümü sessizce kabul edilmez. İlk tamamlama/yıldız/liman/replay/hak/ücretli yardım/Endless politikaları bu kaynağa bağlıdır. Paket güncellemesi seviye kimliğini/sürümünü değiştirerek eski ödülü yeniden dağıtmaz. Raporun ilk beta limanı aritmetiği: 2.755 temel XP, 1.775 kredi, bonus zincirlerinden önce seviye 16, 5 kredi ipucu fiyatı/temel kazanç oranı yaklaşık %0,282. Bunlar başarımlar, oyuncu seviye zincirleri ve günlük gelirler hariç yapılandırma hesabıdır; insan davranışı veya kesin üretim dengesi değildir. Replay limiti geliştirme politikasında 0'dır.

Endless için sürümlü small/normal/dense profilleri cargo, katman, renk/kategori, yönelim, mekanik ve gemi kapasitesi parametreleri taşıyabilir. Bunlar mevcut `VerifiedGeneratedEndlessProvider` ile bağlanır; gerçek canlı bağlamda finite-horizon replay'den geçemeyen dalga authored fallback'e döner. Canlı cargo yerleşimi/pending sahipliği değiştirilmez. Mobil varsayılan güvenli authored provider korunur; yeni profiller varsayılanı değiştiren zorunlu bir üretim kararı değildir. Sonsuz geleceğe çözülebilirlik garantisi verilmez.

CLI: mevcut `generate`, `solve`, `verify`, `alternatives` yanında `pack-report`, `verify-pack`, `export-beta` vardır. `tool/build_beta_pack.dart` tek deneme/adaya ve açık solver bütçelerine sahiptir. Son manifest `packages/game_content/beta/manifest.json`, değerlendirme `docs/verification/gc26-gc28/content-report.json` içindedir.

## GC-27: günlük görevler

Core içindeki `DailyPolicy`, `DailyTemplate`, `DailyMission`, `DailyProgress`, `DailyMissionEngine` mevcut ilerleme/ödül motoruyla çalışır. Geliştirme varsayılanı günde 3 görev, 10 XP + 3 kredi/mission ve manuel claim'dir; sayı, seed, katalog, sürüm, ödül bileşenleri, claim modu ve etkin modlar yapılandırılabilir. XP, tek para ve mevcut yardımcı haklar `RewardBundle` üzerinden verilir.

12 şablon: Journey kazanma, yeni yıldız, yardımsız kazanma, gemi, gerçek lineage yükümlülüğü, tek Endless oturumunda dalga, tek Endless skoru ve beş mekanik. Fiziksel cargo ile yükümlülük ayrıdır. Beş mekanik için görev uygunluğu önceki gerçek kullanım kanıtıyla muhafazakâr belirlenir; henüz erişilemeyen mekanikler yeni oyuncuya verilmez. Uygunluk, profil, dönem, politika sürümü ve seed deterministik seçime katılır. Günün kayıtlı görevleri o gün tekrar seçilmez; katalog güncellemesi ertesi dönemde uygulanır.

Geliştirme dönem politikası UTC'dir; `DailyClock` enjekte edilir, politika offset/sürüm taşır. Dönem high-water monotoniktir: geri saat ve saat dilimi değişimi eski günü tekrar açamaz. İleri sıçrama yalnız görülen son dönemi açar; kaçırılan günler için toplu ödül üretmez. Yerel saat güvenilir sunucu zamanı değildir; çevrimdışı mutlak anti-cheat garantisi yoktur.

İlerleme **otorize terminal settlement** zamanında kaydedilir. Aktif Journey/Endless oturumu gece yarısında sonlandırılmaz veya değiştirilmez. Settlement tarihi ilk save girişiminde sabitlenir. Aynı sonuç iki güne sayılmaz. Başarısız eski gün settlement'ı daha yeni dönem kalıcılaştıktan sonra retry edilirse yeni güne taşınmaz. Böyle bir durumda oyun sonucu/XP korunur; artık kapanmış döneme yeni mission ilerlemesi eklenmez. Önceden kazanılmış fakat alınmamış ödüller kaybolmaz: ortak ödül ledger'ında süresiz claim edilebilir. Henüz tamamlanmamış eski görevler sona erer.

İlerleme mevcut progression engine'in gerçek sonuç istatistikleri farkından gelir. Yeni günlük sayaçları geçersiz komut, seçim, restart veya geri alınmış geçici hareketten türetilmez. Future başlatmak tamamlamak değildir; Linked grup atomiktir. Undo/checkpoint ve compaction sonrası gerçek settle edilmiş mekanik sayaçları yeniden kullanılır. Endless skor/dalga hedefleri tek sonuç semantiğini korur.

`<profile>/dailyMission/<period>/<template>/<version>` kimliği ortak `PlayerReward`/wallet claim kimliğidir. Otomatik/manuel ödüller aynı motoru kullanır. Journey/Endless sonucu, günlük durum, XP ve wallet aynı `AppSession._update` yazmasında saklanır. Yazma başarısızsa başarılı durum yayımlanmaz; retry önceki gerçek durumu kullanır. Eski kayıtlar boş günlük durumla açılır; geçmişten sahte ilerleme türetilmez. Profil reset/değişimi eski profil alanlarını korur, owner/epoch denetimi bekleyen işlemleri ayırır.

Günlük ayrıntılar yalnız güncel dönemi tutar; eski tamamlanmış haklar ortak ledger'dadır. Mevcut 4.096 receipt/ödül güvenlik limitleri unutularak çift ödüle izin verilmez: limit dolunca açık hata gerekir. Bu sınırlı çevrimdışı depolamadır; sınırsız ömür arşivleme kararı verilmedi.

Giriş ödülü varsayılan kapalıdır. Etkinse aynı gün bir kez, en uzun/mevcut seri ve son dönem saklanır; kaçırılan gün reseti yapılandırılabilir. Geri saat veya aynı gün yeniden açılış ödülü çoğaltmaz. Eski günlük ödüller yeni gün ekranından da alınabilir.

Profil → **Günlük görevler** ekranı TR/EN gerçek ilerleme/hedef/ödül/claim ve dönem sonunu gösterir. Resume, elle yenileme ve açık ekranda dönem kontrolü vardır. Kayıt hatası mevcut hata akışıyla gösterilir. Ekran gelecekte değişebilir; domain mantığı UI dışında kalır.

## GC-28: ses

Uygulama başına bir `GameAudioService`, platform katmanında `AudioplayersBackend` vardır. Game Core platform ses kodu içermez. Üretim uygulaması gerçek backend'i oluşturur; domain/widget testleri fake backend kullanabilir. Bağımlılık `audioplayers 6.8.1`: Android/iOS/Web destekli, çoklu kısa efekt ve loop oynatan MIT lisanslı çözüm. Kaynak/lisans: https://pub.dev/packages/audioplayers ve https://pub.dev/packages/audioplayers/license . SDK veya alakasız bağımlılıklar yükseltilmedi; yeni lock girdileri ses paketinin gereken geçişli bağımlılıklarıdır.

`AudioCue` seçim/hedef/taşıma/depo/geri taşıma/Undo, gemi tamamlanma/ayrılma/geliş, dalga/tren, Future başlama/tamamlama/iptal, Consequence, Linked, Balance, Merge/Split/Convert, sonuç, yıldız, seviye, başarım, ödül, rekor ve günlük tamamlanma anlamlarını ayrı tutar. Benzer olaylar manifestteki varlıkları paylaşabilir. Başarısız komut başarı sesi üretmez. Gerçek motor sonucu session/version kimliğiyle tek kez işlenir; grup cargo başına kontrolsüz çoğalma yerine tek event batch'i kullanılır.

15 gerçek WAV: click, select, metal, move, invalid, complete, horn, mechanic, undo, achievement, reward, win, lose, harbor, sailing. Tam liste/kaynak/lisans/format/boyut `apps/mobile/assets/audio/manifest.json` içindedir. Toplam **866.338 bayt**. Kaynak `tools/generate_development_audio.py`; özgün programatik sentez, CC0-1.0, dış kayıt/sample/indirme yok. Efektler kısa PCM16 mono 22.050 Hz; iki özgün 8 saniye müzik loop'u vardır. Bunlar ticari kalite veya nihai müzik tarzı kararı değildir.

Açılış/menü/Journey haritası/oynanış/yoğun/Endless/sonuç müzik profilleri iki loop'u paylaşır. Aynı parça route değişiminde yeniden başlamaz. Tek müzik player'ı kontrollü fade ile geçer; volume dinamik değişir. Dört yeniden kullanılan efekt player'ı, kısa efekt cache'i ve batch limiti vardır. Olay geçmişi O(1)'dir. Ses işlemleri oyun komutlarını bekletmez.

Eski cihaz kapsamlı `music/effects/vibration` tercihleri ve seviyeleri korunur; master mute eklendi. Seviye aralığı 0–1, geçersiz JSON değerleri güvenli varsayılana döner, düzenleme değerleri sınırlanır. Başarılı kayıt sonrası ayarlar anında servise uygulanır. Kayıt başarısızsa eski geçerli tercih kalır.

Pause/resume, background/foreground, yeniden başlatma, sonuç, profil değişimi ve dispose merkezi yaşam döngüsüne bağlıdır. Bekleyen eski efekt işleri epoch ile iptal edilir; müzik işlemleri sıralanır. Backend hataları tutulur, oyun komutu veya kazanma kaydı başarısız sayılmaz. Web autoplay ilk güvenilir kullanıcı etkileşimine kadar bekler. Gerçek Chrome testi erişilebilirlik tıklamalarının Flutter pointer dinleyicisini aşabildiğini buldu; document capture üzerinden yalnız trusted pointer/keyboard/click kabul eden, tek kullanımlık ve temizlenen bir web köprüsü eklendi. Sentetik erişilebilirlik etkinleştirme autoplay kilidini açmaz.

Haptics merkezi servis üzerinden Flutter'ın gerçek light/medium/heavy/selection API'lerini kullanır; Android/iOS için olanak bildirir, Web/desteklenmeyen platform no-op'tur. Kullanıcı kapatabilir; 90 ms throttle çoklu cargo titreşimlerini sınırlar. Fiziksel destek/kalite, interruption, çağrı, Bluetooth cihaz değişimi, batarya, gecikme ve duyulan ses kalitesi ölçülmedi. iOS derleme/cihaz doğrulaması Windows ortamında NOT_TESTED/BLOCKED'dır.

## Alt görev kabul matrisi

PASS yazılım uygulaması ve belirtilen otomatik kanıt kapsamını ifade eder; fiziksel cihaz veya ticari denge onayı değildir.

| Alt görev | Durum | Kısa kanıt |
|---|---|---|
| GC-26.01 | PASS | Mevcut generator/solver/arena/Journey/progression yeniden kullanıldı. |
| GC-26.02 | PASS | Sürümlü paket, exact fingerprint/certificate ve eski kayıt güvenliği. |
| GC-26.03 | PASS | Sekiz eski bölüm + ayrı genişletilebilir 39 beta bölüm. |
| GC-26.04 | PASS | Kademeli sıra, TR/EN metadata, gerçek komut adımları, zorunlu depo örneği. |
| GC-26.05 | PASS | Gerçek footprint/örtüşme/global blocker; 1–5 katman. |
| GC-26.06 | PASS | 39 fiziksel fingerprint; tekrar eden taktik topoloji ailesi açık raporlandı. |
| GC-26.07 | PASS | Dört taktik adayda solver kanıtlı kazanma ve yanlış hedef dalları. |
| GC-26.08 | PASS | 30/48/96/108 generated tanık + bağımsız gerçek win replay. |
| GC-26.09 | PASS | Fiziksel/komut/metrik raporu; ölçülmeyen değerler null, insan dengesi açık. |
| GC-26.10 | PASS | Mevcut limit/yardım sözleşmeleri, yapılandırılabilir sürümlü yıldız toleransları. |
| GC-26.11 | PASS | Mevcut ekonomi politikası/ledger; geliştirme aritmetik raporu. |
| GC-26.12 | PASS | Beş mekanik, Linked/Future; mevcut Merge/Split/Convert ve karma regresyonlar. |
| GC-26.13 | PASS | Sürümlü parametreli dalga profilleri, finite-horizon guard, authored fallback. |
| GC-26.14 | PASS | 39 kabul; mobil profil bağlantısı ve gerçek beta kazanma akışı. |
| GC-26.15 | PASS | CLI generation/verify/report/export; bounded offline üretim. |
| GC-26.16 | PASS | Content/Core/Tools/mobile ve Chrome kanıtları. |
| GC-27.01 | PASS | Sürümlü domain modeli ve yapılandırılabilir politika. |
| GC-27.02 | PASS | 12 gerçek sonuç şablonu, mekanik/mod uygunluğu. |
| GC-27.03 | PASS | Profil/dönem/sürüm/seed determinismi ve kayıtlı setin korunması. |
| GC-27.04 | PASS | UTC/injected clock, monotonic dönem, geri/ileri/zaman dilimi testleri. |
| GC-27.05 | PASS | Gerçek terminal metrics; lineage, Undo/checkpoint ve compaction korunur. |
| GC-27.06 | PASS | Ortak çok bileşenli ödül; atomik otomatik/manuel claim ve retry. |
| GC-27.07 | PASS | İsteğe bağlı login/streak, aynı gün ve kaçırılmış gün güvenliği. |
| GC-27.08 | PASS | Eski kayıt, profil izolasyonu, katalog sürümü, bounded detay ve receipt koruması. |
| GC-27.09 | PASS | TR/EN ekran ve gerçek Chrome claim. |
| GC-27.10 | PASS | Core/mobile/widget/Chrome ve kayıt-ekonomi regresyonları. |
| GC-28.01 | PASS | Mevcut ayarlar, yaşam döngüsü ve gerçek motor olayları incelendi. |
| GC-28.02 | PASS | Merkezi servis + gerçek platform backend, hata izolasyonu. |
| GC-28.03 | PASS | Bağımsız anlamsal cue'lar ve gerçek event bağlantısı/dedup. |
| GC-28.04 | PASS | 15 gerçek özgün dosya, manifest ve CC0 kaynakları. |
| GC-28.05 | PASS | Loop/profiller/tek player/fade/continuity. |
| GC-28.06 | PASS | Gerçek Flutter haptic API, disable/throttle ve Web no-op; donanım testi yok. |
| GC-28.07 | PASS | Eski tercihler korunur; kalıcı seviyeler/master mute. |
| GC-28.08 | PASS | Lifecycle, ownership, autoplay ve kaynak temizliği. |
| GC-28.09 | PASS | Dört efekt + tek müzik player, cache, bounded event state, 866 KB. |
| GC-28.10 | PASS | Fake/backend/domain testleri + gerçek Chrome media playback; donanım kapsamı ayrı. |

Nihai test/derleme kanıtları ve güncel sayılar `verification/gc26-gc28/README.md` içindedir. Düzeltilen geliştirme hataları: beta sonuç başlığının eski localization sözlüğüne yönelmesi ve Web erişilebilirlik etkileşiminde audio unlock'un kaçırılması. Test silme/skip/zayıflatma yapılmadı.

## Sunum ve sonraki tasarım için API'ler

Mevcut `JourneyMapSnapshot`, `JourneyMapNode`, `JourneyCampaign`/`JourneyProgress`, `JourneyStarPresentation`, `PlayerSettlement` ve progression widget sözleşmeleri korunur. Yeni `ContentPack.report/economyReport`, `ContentEntry.tutorialKeys/tutorialSteps/difficultyReport`, `DailyProgress.missions`, hedef/ratio/complete/claim ID, `DailyPolicy.end`, streak alanları ve ortak `PlayerReward` bileşenleri salt-okunur sunuma açıktır. `GameAudioService` tercih, capability, waitingForGesture ve lastError alanlarını sağlar. Mevcut kaydetme/hata UI akışları yeniden kullanılır; domain mantığı ekranlara taşınmadı.

Değişiklik kapsamı: Core generator/sertifika ve progression daily part; Content paket/recipe/gömülü beta veri/rapor; Tools CLI/beta builder; Mobile application/session, audio altyapısı, beta/daily ekranları, mevcut profil/ayar/oyun bağlantıları ve TR/EN; yeni testler, ses dosyaları, oluşturma/smoke araçları ve bu belgeler. Başlangıçtaki kullanıcı değişiklikleri `verification/gc26-gc28/git-before.txt` ile ayrılır. 45 Quayside HD grafik hash'i, HEAD, branch ve stage bütünlüğü nihai integrity kanıtında karşılaştırılır.

Görevde düzenlenen mevcut dosyalar ve oluşturulan yeni dosyaların tam kaynak envanteri: [changed-files.md](verification/gc26-gc28/changed-files.md).
