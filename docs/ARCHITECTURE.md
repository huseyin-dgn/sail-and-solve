# Sail & Solve — Mimari

## Mevcut sınırlar

- Monorepo: `apps/mobile` Flutter uygulaması; `packages/game_core` saf Dart paketidir.
- Mobile: Application profil/tercih/oturum yönetir; Infrastructure yerel
  `shared_preferences` erişimini sağlar; Presentation tema, navigasyon ve
  ARB tabanlı Türkçe/İngilizce metinleri yönetir.
- Game Core: Flutter, Flame, platform API'leri, grafik, ses, reklam ve kullanıcı
  arayüzünden bağımsızdır. GC-01 yeni bağımlılık eklemez.
- Uygulamanın mevcut yerel profil kaydı oyun kaydı değildir; gelecekteki oyun
  ilerlemesi/oturum depolamasından ayrı tutulacaktır.

## GC-01'de uygulananlar

Mevcut `lib/src/entities` dizininde değişmez kimlik, hücre boyutu, koordinat,
yönelim, konteyner/özellik, tren/vagon, gemi/kapasite/yükleme noktası ve geçici
depo modelleri bulunur. `lib/src/modes` yalnızca mod ve zorluk enumlarını içerir.
Public giriş noktası `package:game_core/game_core.dart` olarak kalır;
`gameCorePackageName` kaldırılmaz veya yeniden adlandırılmaz.

Constructor doğrulamaları release çalıştırmada da etkindir; `assert` tabanlı
doğrulama kullanılmaz. Listeler sahiplenilmeden önce kopyalanıp değiştirilemez
hale getirilir. Kimlik ve geometrik değerler değer eşitliği sağlar; entity
snapshot'ları için yalnızca kimliğe dayalı eşitlik politikası eklenmemiştir.
Giriş listelerinin sırası korunur; rastgele kimlik, saat, ağ veya platform verisi kullanılmaz.

Bu modeller yalnızca temel yapısal bütünlüğü doğrular. Geçerli bir constructor
sonucu, fiziksel olarak yerleştirilebilir veya çözülebilir bir bölüm anlamına gelmez.

## Kesinleşmiş gelecek mimari

Oyun durumunda tek yetkili motor kullanılacaktır. UI yalnızca niyeti iletecek,
geçerli durum geçişini motor belirleyecektir. Bölüm ve mekanik yapılandırmaları
veri odaklı olacak; GM01–GM05 bağımsız ve birlikte etkinleştirilebilecektir.
Zamana bağlı davranışlar FPS'den bağımsız ve deterministik tasarlanacaktır.

## Teknik öneriler; henüz uygulanmadı

- Mevcut boş `commands`, `contracts`, `events`, `matching`, `rules`, `scheduling`,
  `state`, `systems` dizinleri ilerleyen görevlerde gerçek ihtiyaçla doldurulabilir.
- Komut doğrulama/durum geçişi, rezervasyon ve eşzamanlı işlem sırası ayrı
  test edilebilir sorumluluklar olabilir; kesin API bu görevde seçilmez.
- Sunum ve kayıt adaptörleri domain snapshot'larına dışarıdan bağlanmalıdır.
- Sıralamaya hash kodu, hash koleksiyonu gezinme sırası, wall-clock veya FPS
  kaynaklı tesadüfler karıştırılmamalıdır. Kimlik sırası biçimi açık karardır.

GC-01 motor, taşıma, kuyruk, zamanlayıcı, eşleştirme, denge hesabı, dönüşüm,
çözücü veya serileştirme katmanı içermez. Sonraki adım [GC-02](DEVELOPMENT_ROADMAP.md)
için açık kararların ilgili alt kümesini netleştirip bağımsız kapsam oluşturmaktır.
