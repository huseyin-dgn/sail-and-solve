# GC-26–GC-28 doğrulama — 2026-12-04

Ana rapor ve 36 alt görevin ayrı kabul matrisi: [GC26_GC28_CONTENT_DAILY_AUDIO.md](../../GC26_GC28_CONTENT_DAILY_AUDIO.md).

| Nihai kontrol | Sonuç | Kanıt |
|---|---|---|
| Core tam regresyon | 609 PASS; 6 yeni test | `core-full.log` |
| Content tam regresyon | 10 PASS; 9 yeni test | `content-full.log` |
| Tools tam regresyon | 1 PASS; yeni CLI komutları ayrıca gerçek çalıştırıldı | `tools-full.log`, `content-report.json` |
| Mobile tam regresyon | 369 PASS; 16 yeni test | `mobile-full.log` |
| Native paket toplamı | 989 PASS | Yukarıdaki dört suite, birer kez sayıldı |
| Chrome Core ilk grup | 24 PASS | `chrome-core.log` |
| Chrome ekonomi/solver/compaction grubu | 29 PASS; ilk grupla örtüşmez | `chrome-regression.log` |
| Chrome Core toplam | 53 PASS | Önceki 40 test + 6 daily testi + 7 ek generator browser testi |
| Native + Chrome final suite toplamı | 1.042 başarılı test; tekrarlar hariç | 989 + 53 |
| Yeni beta içerik | 39/39 kabul; 0 ret; her biri gerçek win replay | `beta-generation.log`, `content-full.log`, `content-report.json` |
| Yapısal çeşitlilik | 39 fiziksel fingerprint; dört taktik örnek aynı graph ailesi | `content-report.json` |
| Büyük generated adaylar | 30/48/96/108 cargo doğrulandı | `beta-generation.log`, `core-full.log`, `content-full.log` |
| Statik analiz | No issues found | `workspace-analysis.log` |
| Görev kapsamı format | PASS; görev dosyalarıyla sınırlı | `format-scoped-final.log` |
| Gerçek release Chrome uygulaması | PASS | `release-chrome.log` |
| Android debug APK | PASS | `android-build-final.log` |
| Flutter Web release | PASS; Wasm dry-run da başarılı | `web-build-final.log` |
| Git whitespace kontrolü | PASS | `diff-check.log` |
| Grafik/branch/HEAD/stage | 45/45 hash aynı, develop, HEAD aynı, stage boş | `integrity.json`, `art-before.json`, `art-after.json` |

Chrome uygulama kanıtı gerçek UI komutlarıyla yeni misafir profili kullanır: authored Journey kazanma, 95 XP, 90 kredi; gerçek 5 kredilik ipucu sonrası 85 kredi; Endless sonucu ve reload güvenliği; günlük manuel claim sonrası +3 kredi; yeni beta bölümünün gerçek kazanması ve kampanya kaydı. Domain state veya localStorage enjekte edilmez. Yeni browser framework kurulmadı; mevcut Playwright/Chrome altyapısı kullanıldı.

Ses kanıtı, gerçek `HTMLMediaElement.play()` promise başarısını ve ilerleyen `currentTime` değerlerini gözler. Son logda `harbor`, `sailing`, `select`, `metal`, `complete`, `horn`, `win` dosyaları gerçek playback gösterir. İlk kullanıcı etkileşimi öncesinde playback olmaması ayrıca assert edilir. Bu, fiziksel hoparlörden duyulan ses kalitesinin ölçümü değildir.

Başlangıçtaki Chrome otomasyonu yeni ekranların erişilebilirlik isimleri/sınırsız hamle göstergesi için uyarlandı. Bu çalışma ayrıca gerçek Web audio unlock hatasını buldu: semantics etkileşimi Flutter pointer dinleyicisine düşmüyordu. Trusted browser activation köprüsüyle giderildi ve aynı gerçek uygulama smoke'u başarıyla tamamlandı. Beta sonuç başlığındaki localization hatası da widget testiyle bulunup düzeltildi. Nihai suite'lerde skip veya başarısız test yoktur.

Tekrar çalıştırmalar toplam sayıya eklenmez: `core-targeted.log` (13), `audio-daily-targeted.log` (13), `widget-final.log` (3), `chrome-new-final.log` (13; ilk Chrome grubuyla örtüşür) ve düzeltme sonrası yeniden yürütülen tam suite'ler regresyon kanıtıdır. Güncel `*-full.log` dosyaları en son başarılı çalıştırmayı tutar. Yeni native test sayısı 31'dir: Core 6 + Content 9 + Mobile 16.

Ses manifesti 15 dosya/866.338 bayt, CC0-1.0 özgün sentez olarak kaynakta tutulur. Native haptic API çağrıları, kullanıcı disable, throttle ve desteklenmeyen platform no-op davranışı testlidir. Fiziksel Android/iOS haptic kalitesi, telefon çağrısı/interruption, kulaklık/Bluetooth, gecikme, batarya ve cihaz FPS/bellek ölçümleri **NOT_TESTED**. iOS build Windows üzerinde **BLOCKED/NOT_TESTED**. İnsan oynanış dengesi ve ticari ses kalitesi **NOT_TESTED**.

Komutlar Flutter SDK `C:\dev\flutter` ile ilgili paket dizininde çalıştırıldı: `dart test`, `flutter test`, `dart analyze`, görev dosyaları için `dart format`, `flutter build web --release`, `flutter build apk --debug`. Chrome testleri `dart test --platform chrome` ile daily/generator/XP/achievement/economy/reward/safety/paid-assistance/limits/solver/compaction dosyalarını kapsar. Paket raporu `dart run packages/level_tools/bin/level_tools.dart pack-report --out docs/verification/gc26-gc28/content-report.json` ile oluşturulur. Release UI kanıtı `tools/content_daily_audio_chrome_smoke.py` ile, yerel `127.0.0.1:8766` sunucusunda yürütülür.

Derleme çıktıları: `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` ve `apps/mobile/build/web/`. Loglar repository'nin mevcut ignore kuralları nedeniyle yerel kalabilir. Kullanıcı değişikliklerinin başlangıç durumu `git-before.txt`, son durum `git-after.txt` içindedir. Reset/stash/stage/commit/push veya uzak workflow tetiklemesi yapılmadı. Yalnız görev kapsamındaki dosyalar biçimlendirildi; önceki alakasız format farkları topluca düzeltilmedi.
