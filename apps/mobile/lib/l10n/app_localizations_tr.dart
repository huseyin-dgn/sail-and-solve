// SDK compatibility delegates; migrate alongside the SDK's split UI packages.
// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get storeTitle => 'Mağaza · geliştirme';

  @override
  String get storeDeletionNotice =>
      'Finansal işlem veya makbuzu bulunan hesaplar silinmeden önce saklama/iade incelemesi gerektirir. Bekleyen haklar korunur; otomatik finansal hesap kapatma kullanılamaz.';

  @override
  String get storeHint => 'Mevcut Endless ipucu';

  @override
  String storeHintSuggestion(String cargo, String target) {
    return 'İpucu: $cargo → $target';
  }

  @override
  String get storeHintPrepared =>
      'Mevcut motor bu düzen için geçerli bir ipucu hazırladı.';

  @override
  String get storeCreditPack =>
      'Geliştirme kredi paketi · platform mağazası kullanılamıyor';

  @override
  String get storeRewarded => 'İsteğe bağlı ödüllü reklam · kullanılamıyor';

  @override
  String get storeOtherHelp => 'Diğer yardımlar · desteklenmiyor';

  @override
  String get storePersonal => 'Kişisel çevrimdışı kredi';

  @override
  String get storeVerified => 'Sunucu geliştirme kredisi';

  @override
  String get storeTrust =>
      'Aynı para birimi, ayrı kaynaklar. Kişisel kayıtlar sunucu kredisi oluşturamaz. İki bakiye de sıralamalı oyunda kullanılamaz.';

  @override
  String get storeLinkRequirement =>
      'Sunucu ipucunu kullanmadan önce bu hesabın kişisel profilini açıkça bağlayın veya geri yükleyin ve bulut yedeğini kaydedin. Sunucu bakiyesine kredi eklenmez. Ardından normal oturumu açın.';

  @override
  String storeOfflineHint(int price, int limit) {
    return 'Kişisel ipucu · $price kredi · oturum başına en fazla $limit';
  }

  @override
  String get storeOpenRun => 'Mevcut ipucu için normal Endless aç';

  @override
  String storeBuy(int price) {
    return 'Sunucu ipucu hakkı al · $price kredi';
  }

  @override
  String get storeConfirm =>
      'Bu geliştirme işlemi onaylansın mı? Ücretsiz ipuçları korunur. Sunucu kredisi kişisel cüzdanı değiştirmez.';

  @override
  String get storeUse => 'Hakkı bu kişisel oturumda kullan';

  @override
  String get storeRecover =>
      'Bekleyen ipucunu kurtar · hazırlanmış oturumu geri yükle';

  @override
  String get storeRecoveryNotice =>
      'Sunucu onayı sonrası hazırlanmış kişisel oturum geri yüklensin mi? Önceki yerel kopya yedeklenir. Yeni hak üretilmez.';

  @override
  String get storeRefresh => 'Sunucu geçmişini yenile';

  @override
  String get storeRetry => 'Aynı satın almayı yeniden dene';

  @override
  String get storeHistory => 'Sunucu işlemleri ve haklar';

  @override
  String get storeAvailable => 'Kullanılabilir';

  @override
  String get storeConsumed => 'Kullanıldı';

  @override
  String get storeReversed => 'Geri alındı';

  @override
  String get storeCreditEntry => 'Geliştirme sunucu kredisi';

  @override
  String get storeDebitEntry => 'İpucu satın alma';

  @override
  String get storeUnavailable =>
      'Online mağaza kullanılamıyor. Normal çevrimdışı oyun devam eder.';

  @override
  String get storePending =>
      'İşlem bekliyor veya yeniden denenmeli. Kalıcı onay gelmeden başarı gösterilmez.';

  @override
  String get storeCommitted => 'İşlem kalıcılaştı. Makbuz sunucuda kayıtlı.';

  @override
  String get storeInsufficient =>
      'Sunucu kredisi yetersiz. Kişisel bakiyeniz değişmedi.';

  @override
  String get storeProviderNotice =>
      'Gerçek ödeme ve reklam istekleri kapalı. Yayından önce sağlayıcı hesapları, doğrulama, consent, kapasite ve platform testleri gereklidir.';

  @override
  String get back => 'Geri dön';

  @override
  String get showPassword => 'Şifreyi göster';

  @override
  String get hidePassword => 'Şifreyi gizle';

  @override
  String get loading => 'Yükleniyor';

  @override
  String get ok => 'Tamam';

  @override
  String get gameCategory => 'LİMAN BULMACASI';

  @override
  String get tagline => 'Yelken aç. Keşfet. Çöz.';

  @override
  String get loadFailure =>
      'Yerel veriler okunamadı. Kayıtlar korunuyor; lütfen tekrar deneyin.';

  @override
  String get retry => 'Tekrar dene';

  @override
  String get welcomeTitle => 'Liman seni bekliyor.';

  @override
  String get harborGuide => 'Limanı keşfet';

  @override
  String get continueGuest => 'Misafir olarak devam et';

  @override
  String get signIn => 'Giriş yap';

  @override
  String get createAccount => 'Hesap oluştur';

  @override
  String get welcomeAccountNotice =>
      'Hesap işlemleri henüz kullanılamıyor.\nMisafir olarak keşfetmeye başlayabilirsin.';

  @override
  String get forgotPassword => 'Şifremi unuttum';

  @override
  String get authFailed => 'İşlem tamamlanamadı';

  @override
  String get authFailedMessage =>
      'Hesap servisine şu anda ulaşılamıyor. Lütfen daha sonra tekrar deneyin.';

  @override
  String get resetSubtitle => 'Hesabına yeniden yelken aç.';

  @override
  String get authSubtitle => 'Yeni bir yolculuğa merhaba.';

  @override
  String get username => 'Kullanıcı adı';

  @override
  String get email => 'E-posta';

  @override
  String get password => 'Şifre';

  @override
  String get confirmPassword => 'Şifre doğrulama';

  @override
  String get sendReset => 'Sıfırlama bağlantısı gönder';

  @override
  String get accountSoon => 'Hesap işlemleri yakında';

  @override
  String get authNotice =>
      'Hesap servisi henüz bağlı değil. Giriş, kayıt ve şifre sıfırlama kullanılamıyor; e-posta gönderilmez.';

  @override
  String get alreadyAccount => 'Zaten hesabın var mı? Giriş yap';

  @override
  String get profileTitle => 'Oyuncu profili';

  @override
  String get settings => 'Ayarlar';

  @override
  String get yourHarbor => 'SENİN LİMANIN';

  @override
  String get menuTagline => 'Rotanı çiz, limanı çöz.';

  @override
  String get play => 'Oyna';

  @override
  String get artNotice => 'Liman illüstrasyonu';

  @override
  String get endGuest => 'Misafir oturumunu sonlandır';

  @override
  String get gameMode => 'Oyun modu';

  @override
  String get modeSubtitle => 'Hangi rotaya yelken açacaksın?';

  @override
  String get journeyDescription => 'Yeni limanlara uzanan bir yolculuk.';

  @override
  String get endlessDescription => 'Ufkun ötesine yelken aç.';

  @override
  String get gameUnavailable => 'Oynamak için Journey veya Endless modunu seç.';

  @override
  String get comingSoon => 'OYNA';

  @override
  String get onboardingTrainTitle => 'Trenden yükleri al';

  @override
  String get onboardingTrainDescription =>
      'Vagonlardan gelen konteynerleri doğru sırayla yönet.';

  @override
  String get onboardingStorageTitle => 'Geçici depoyu akıllıca kullan';

  @override
  String get onboardingStorageDescription =>
      'Yükleri kısa süreli depolayarak sırayı düzelt.';

  @override
  String get onboardingShipTitle => 'Gemilere doğru yükle';

  @override
  String get onboardingShipDescription =>
      'Doğru konteynerleri doğru gemilere gönder.';

  @override
  String get onboardingRouteTitle => 'Limanı çöz, rotayı yönet';

  @override
  String get onboardingRouteDescription =>
      'Hamlelerini planla ve liman akışını ustalıkla çöz.';

  @override
  String get guideHeading => 'LİMAN REHBERİ';

  @override
  String get skip => 'Atla';

  @override
  String get readyContinue => 'Hazırım, devam et';

  @override
  String get continueLabel => 'Devam et';

  @override
  String get profileSubtitle => 'Limanına kendi imzanı at.';

  @override
  String get guestAccount => 'Misafir hesap';

  @override
  String get chooseAvatar => 'Avatar seç';

  @override
  String get saveName => 'Adı kaydet';

  @override
  String get accountManagement => 'Hesap yönetimi';

  @override
  String get returnMenu => 'Ana menüye dön';

  @override
  String get avatarSubtitle => 'Denizci ruhunu yansıt.';

  @override
  String get avatarCaptain => 'Kaptan';

  @override
  String get avatarSailor => 'Denizci';

  @override
  String get avatarAnchor => 'Çapa';

  @override
  String get avatarShip => 'Gemi';

  @override
  String get avatarCompass => 'Pusula';

  @override
  String get avatarLighthouse => 'Deniz feneri';

  @override
  String get avatarContainer => 'Konteyner';

  @override
  String get avatarCrane => 'Vinç';

  @override
  String get accountSubtitle => 'Bu cihazdaki misafir hesabın.';

  @override
  String get localPlayerId => 'Yerel oyuncu kimliği';

  @override
  String get localProfileNotice =>
      'Profilin yalnızca bu cihazda saklanır. Hesap servisi ve bulut eşitleme henüz bağlı değil.';

  @override
  String get editProfile => 'Profili düzenle';

  @override
  String get signOut => 'Oturumu kapat';

  @override
  String get settingsSubtitle => 'Limanını kendine göre ayarla.';

  @override
  String get soundPreferences => 'Ses tercihleri';

  @override
  String get soundNotice =>
      'Geliştirme sesleri. Ses ilk etkileşiminizden sonra başlar; titreşim cihazınıza bağlıdır.';

  @override
  String get masterMute => 'Tüm sesleri kapat';

  @override
  String get music => 'Müzik';

  @override
  String get musicVolume => 'Müzik ses seviyesi';

  @override
  String get effects => 'Ses efektleri';

  @override
  String get effectsVolume => 'Ses efektleri seviyesi';

  @override
  String get controls => 'Kontroller';

  @override
  String get vibration => 'Titreşim';

  @override
  String get reduceAnimations => 'Animasyonları azalt';

  @override
  String get systemMotionNotice =>
      'Cihazın azaltılmış animasyon tercihi her zaman korunur.';

  @override
  String get languagePreference => 'Dil tercihi';

  @override
  String get preferredLanguage => 'Tercih edilen dil';

  @override
  String get systemLanguage => 'Cihaz dili';

  @override
  String get languageNotice => 'Dil değişiklikleri hemen uygulanır.';

  @override
  String get about => 'Uygulama hakkında';

  @override
  String get localDataManagement => 'Yerel veri yönetimi';

  @override
  String get resetSettings => 'Ayarları sıfırla';

  @override
  String get resetSettingsTitle => 'Ayarlar sıfırlansın mı?';

  @override
  String get resetSettingsMessage =>
      'Ses, kontrol ve dil tercihleri varsayılan değerlere dönecek. Profilin ve oturumun korunacak.';

  @override
  String get resetProfile => 'Yerel profili sıfırla';

  @override
  String get resetProfileTitle => 'Profil sıfırlansın mı?';

  @override
  String get resetProfileMessage =>
      'Oyuncu adı, avatar ve yerel oyuncu kimliği sıfırlanacak. Yeni bir yerel profil oluşturulacak. Ayarlar, tanıtım durumu ve misafir oturumu korunacak.';

  @override
  String get clearAll => 'Tüm yerel verileri temizle';

  @override
  String get clearAllTitle => 'Tüm veriler temizlensin mi?';

  @override
  String get clearAllMessage =>
      'Bu uygulamadaki profil, tercihler, misafir oturumu ve tanıtım durumu silinecek. Karşılama ekranına döneceksin. Bu işlem geri alınamaz.';

  @override
  String get reset => 'Sıfırla';

  @override
  String get confirm => 'Onayla';

  @override
  String get cancel => 'İptal';

  @override
  String get saveFailed => 'Değişiklik kaydedilemedi';

  @override
  String get saveFailedMessage =>
      'Yerel depolamaya ulaşılamadı. Veriler değiştirilmedi. Lütfen tekrar deneyin.';

  @override
  String get logoutTitle => 'Oturumu kapat?';

  @override
  String get logoutMessage =>
      'Karşılama ekranına döneceksin. Yerel profilin ve tercihlerin korunacak.';

  @override
  String get nameTooShort => 'En az 2 karakterlik bir kullanıcı adı yazın.';

  @override
  String get nameTooLong => 'Kullanıcı adı en fazla 24 karakter olmalı.';

  @override
  String get nameControlCharacters =>
      'Kullanıcı adında kontrol karakteri olamaz.';

  @override
  String get invalidEmail => 'Geçerli bir e-posta adresi yazın.';

  @override
  String get shortPassword => 'Şifre en az 8 karakter olmalı.';

  @override
  String get passwordMismatch => 'Şifreler eşleşmiyor.';

  @override
  String get selectChapters => 'Bölümleri gör';

  @override
  String get chapterSelection => 'Bölüm seçimi';

  @override
  String get chapterSubtitle => 'Yeni limanlar burada yer alacak.';

  @override
  String get noChaptersTitle => 'Henüz bölüm yok';

  @override
  String get noChaptersMessage =>
      'Gerçek bölüm içerikleri henüz eklenmedi. Hazır olduklarında burada listelenecekler.';

  @override
  String get returnModes => 'Mod seçimine dön';

  @override
  String get startGame => 'Oyunu başlat';

  @override
  String get journeyDetail =>
      'Journey ile yeni limanları keşfet. Gerçek bölümler eklendiğinde bölüm listesinden erişebileceksin.';

  @override
  String get endlessDetail =>
      'Yenilenen yükler ve gemilerle limanı yönet. Oturumunu kaydedip daha sonra devam et.';

  @override
  String get helpCenter => 'Yardım merkezi';

  @override
  String get helpSubtitle => 'Limanında yolunu bul.';

  @override
  String get aboutGame => 'Oyun hakkında';

  @override
  String get gameDescription =>
      'Sail & Solve, deniz temalı bir liman bulmaca oyunudur.';

  @override
  String get developmentNotice =>
      'Geliştirme sürümü. Geliştirme bölümleri oynanabilir; üretim içerikleri hazırlanıyor.';

  @override
  String get guestQuestion => 'Misafir hesabı nedir?';

  @override
  String get guestAnswer =>
      'Hesap açmadan uygulamayı keşfedebilirsin. Profilin bu cihazda saklanır; çıkış yapmak onu silmez.';

  @override
  String get offlineQuestion => 'Çevrimdışı kullanılabilir mi?';

  @override
  String get offlineAnswer =>
      'Kurulu uygulamada profilini ve tercihlerini çevrimdışı yönetebilirsin. Web sürümünün ilk yüklenmesi bağlantı gerektirebilir. Henüz oynanabilir oyun yoktur.';

  @override
  String get storageQuestion => 'Profil bilgilerim nasıl saklanıyor?';

  @override
  String get storageAnswer =>
      'Oyuncu kimliği, ad, avatar ve tercihler yalnızca yerel uygulama depolamasında saklanır. Bulut yedeği yoktur. Tarayıcı verilerini silmek veya uygulamayı kaldırmak bu kayıtları silebilir.';

  @override
  String get settingsQuestion => 'Ayarları nasıl değiştiririm?';

  @override
  String get settingsAnswer =>
      'Ana menüdeki ayarlar düğmesini aç. Dil ve azaltılmış animasyon tercihi hemen uygulanır. Ses ve titreşim seçenekleri şu anda yalnızca kaydedilir.';

  @override
  String get resetQuestion => 'Yerel verileri nasıl sıfırlarım?';

  @override
  String get resetAnswer =>
      'Ayarlar içindeki yerel veri yönetimini kullan. Ayarları, profili veya tüm uygulama verilerini ayrı ayrı sıfırlayabilirsin. İşlemden önce onay istenir.';

  @override
  String get accountQuestion => 'Gerçek hesap işlemleri kullanılabilir mi?';

  @override
  String get accountAnswer =>
      'Giriş, kayıt ve şifre sıfırlama servis bağlı olmadığı için kapalıdır. E-posta gönderilmez; şifre veya erişim anahtarı kaydedilmez.';

  @override
  String get faq => 'Sık sorulan sorular';

  @override
  String get playQuestion => 'Neden oyun başlatamıyorum?';

  @override
  String get playAnswer =>
      'Bu aşamada yalnızca uygulama ekranları ve navigasyon hazırdır. Oyun modları ve gerçek bölümler sonraki aşamalarda geliştirilecektir.';

  @override
  String get licenses => 'Açık kaynak lisansları';

  @override
  String playerGreeting(String name) {
    return '$name\nMisafir oyuncu';
  }

  @override
  String avatarLabel(String name) {
    return '$name avatarı';
  }

  @override
  String onboardingStep(int current, int total) {
    return 'Tanıtım $current / $total';
  }

  @override
  String onboardingBadge(int step) {
    return '0$step / LİMANI KEŞFET';
  }

  @override
  String volumeValue(String label, int value) {
    return '$label: %$value';
  }

  @override
  String percentValue(int value) {
    return 'Yüzde $value';
  }

  @override
  String versionLabel(String version) {
    return 'Sürüm $version';
  }

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get progressLevel => 'Oyuncu seviyesi';

  @override
  String get progressXp => 'Toplam XP';

  @override
  String get progressCurrency => 'Oyun parası';

  @override
  String get progressAchievements => 'Başarımlar';

  @override
  String get progressRewards => 'Ödüller';

  @override
  String get progressRecords => 'Kişisel rekorlar ve son oturumlar';

  @override
  String get progressScore => 'Skor';

  @override
  String get progressNewRecord => 'Yeni kişisel rekor';

  @override
  String get progressPreviousRecord => 'Önceki rekor';

  @override
  String get progressClaim => 'Ödülü talep et';

  @override
  String get progressClaimed => 'Talep edildi';

  @override
  String get progressHidden => 'Gizli başarım';

  @override
  String get progressDevelopment =>
      'Geliştirme politikası; değerler nihai değildir.';

  @override
  String get progressSaveError => 'İlerleme kaydedilemedi. Yeniden deneyin.';

  @override
  String get progressPurchaseError =>
      'Satın alma kullanılamıyor veya bakiye yetersiz. Para harcanmadı.';

  @override
  String get progressPurchaseSuccess => 'İpucu satın alındı ve kaydedildi.';

  @override
  String progressBuyHint(int price) {
    return 'Geliştirme ipucu: $price oyun parası';
  }

  @override
  String progressRewardTotals(int xp, int currency) {
    return '+$xp XP / +$currency oyun parası';
  }

  @override
  String progressNext(int xp) {
    return 'Sonraki seviyeye $xp XP';
  }

  @override
  String get progressMaximum => 'Yapılandırılan en yüksek seviyeye ulaşıldı';

  @override
  String progressConfirmPurchase(int price) {
    return 'Geçerli bir ipucu için $price oyun parası harcansın mı? Ücretsiz ipucu hakları korunur.';
  }

  @override
  String progressAchievementName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'achievement_first': 'İlk yolculuk',
      'achievement_three': 'Üç yıldız',
      'achievement_port': 'Liman tamamlandı',
      'achievement_cargo': 'Yük yükümlülükleri',
      'achievement_ships': 'Ayrılan gemiler',
      'achievement_waves': 'Endless dalgaları',
      'achievement_future': 'Future Move tamamlandı',
      'achievement_consequence': 'Alan transferi',
      'achievement_linked': 'Linked Cargo transferi',
      'achievement_balance': 'Dengeli gemi tamamlandı',
      'achievement_transformation': 'Yük dönüştürüldü',
      'achievement_unassisted': 'Yardımsız zafer',
      'achievement_level': 'Oyuncu seviyesi hedefi',
      'other': 'Başarım',
    });
    return '$_temp0';
  }

  @override
  String progressAchievementDescription(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'achievement_first_description': 'İlk Journey bölümünü tamamla.',
      'achievement_three_description': 'Bir bölümde gerçek üç yıldız kazan.',
      'achievement_port_description':
          'Bir limandaki gerekli doğrulanmış bölümleri tamamla.',
      'achievement_cargo_description':
          'Yük yükümlülüklerini tamamla; dönüştürülen kökler bir kez sayılır.',
      'achievement_ships_description': 'Gerçek sonuçlarda gemiler gönder.',
      'achievement_waves_description':
          'Tek bir Endless oturumunda hedef dalgaya ulaş.',
      'achievement_future_description':
          'Bir Future Move tamamla; yalnızca planlamak sayılmaz.',
      'achievement_consequence_description':
          'Alanlar arasında geçerli transfer tamamla.',
      'achievement_linked_description':
          'Atomik bir Linked Cargo transferi tamamla.',
      'achievement_balance_description':
          'Denge kurallarını sağlayan bir gemiyi gönder.',
      'achievement_transformation_description':
          'Geçerli bir yük dönüşümü tamamla.',
      'achievement_unassisted_description':
          'Yardım, Undo veya checkpoint geri yükleme kullanmadan kazan.',
      'achievement_level_description':
          'Yapılandırılan oyuncu seviyesi hedefine ulaş.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get betaContent => 'Beta içerik';

  @override
  String get onlineAccount => 'Çevrimiçi hesap';

  @override
  String get onlineDelete => 'Çevrimiçi hesabı sil';

  @override
  String get onlineDeleteNotice =>
      'Kapatma talebi oluşturulsun, bulut verileri ve herkese açık profil temizlensin ve çevrimiçi işlemler durdurulsun mu? Finansal kayıtlar ve haklar korunur; silme inceleme bekleyebilir. Yerel oyun verisi bu cihazda korunur.';

  @override
  String get rankedTitle => 'Doğrulanmış Endless beta';

  @override
  String get rankedNotice =>
      'İsteğe bağlı, 12 cargo ile sınırlı sıralamalı oturum. Yardım, süre puanı, XP veya kredi ödülü yoktur. Kişisel çevrimdışı rekorlar ve özel bulut yedekleri doğrulanmış skordan ayrıdır.';

  @override
  String get rankedRequiresAccount =>
      'E-postası doğrulanmış kalıcı çevrimiçi hesap ve yapılandırılmış replay sunucusu gerekir. Normal Endless çevrimdışı oynanabilir.';

  @override
  String get rankedStart => 'Sunucudan sıralamalı oturum başlat';

  @override
  String get rankedRetry => 'Bekleyen sıralama gönderimini yeniden dene';

  @override
  String get rankedDiscard => 'Sıralamalı oturumdan ayrıl';

  @override
  String get rankedRefresh => 'Doğrulanmış sıralamayı yenile';

  @override
  String get rankedOwn => 'Doğrulanmış en iyi skor';

  @override
  String get rankedGoal => 'Sıralamalı cargo hedefi';

  @override
  String get rankedSubmit => 'Sunucu doğrulamasına gönder';

  @override
  String get rankedVerified => 'Sunucu doğruladı';

  @override
  String get rankedRejected => 'Sunucu bu replay\'i reddetti';

  @override
  String get rankedPending =>
      'Doğrulama bekliyor; sunucunun geçerlilik süresi içinde yeniden deneyin';

  @override
  String get cloudSave => 'Özel bulut yedeği';

  @override
  String get cloudLastSync => 'Son başarılı eşitleme (UTC)';

  @override
  String get cloudLocal => 'Yerel kopya';

  @override
  String get cloudRemote => 'Bulut kopyası';

  @override
  String get cloudSync => 'Şimdi eşitle';

  @override
  String get cloudChooseLocal => 'Bu yerel kopyayı kullan';

  @override
  String get cloudRestore => 'Bulut kopyasını geri yükle';

  @override
  String get cloudConflictNotice =>
      'Kredi veya receipt birleştirmeden seçilen kopya korunur. Yerel kurtarma yedeği tutulur. Geri yükleme bu profilin ilerlemesini değiştirir ve aktif oyun oturumunu geçersiz kılar. Devam edilsin mi?';

  @override
  String get cloudSynced => 'Bulut yedeği kaydedildi';

  @override
  String get cloudSyncing => 'Bulut yedeği kaydediliyor';

  @override
  String get cloudConflict => 'İki kopya farklı. Korunacak kopyayı seçin.';

  @override
  String get cloudPending => 'Yerel değişiklikler bekliyor';

  @override
  String get cloudOversized =>
      'Yedek 2 MiB sınırını aşıyor; yerel oyun korunuyor.';

  @override
  String get cloudQuota =>
      'Tam işlem geçmişi doldu. Yerel oyun kullanılabilir; arşivleme için gelecekte güvenli migration gerekir.';

  @override
  String get cloudRetry =>
      'Servis yoğun veya kullanılamıyor; sınırlı yeniden deneme planlandı.';

  @override
  String get cloudReady =>
      'Yerel oyun kullanılabilir. Profili aktarın veya mevcut özel yedeğinizi geri yükleyin.';

  @override
  String get onlineUnavailable =>
      'Çevrimiçi servisler yapılandırılmamış. Yerel oyun kullanılabilir.';

  @override
  String get onlineCheckAccount =>
      'Hesap durumunu kontrol edin ve gerekiyorsa size gönderilen bağlantıyla e-postanızı doğrulayın.';

  @override
  String get onlinePrivateNotice =>
      'Bulut kayıtları özel kişisel yedeklerdir. Çevrimdışı XP, kredi ve skorlar doğrulanmış çevrimiçi ödül veya sıralama kanıtı değildir.';

  @override
  String get onlineAnonymousWarning =>
      'Cihaz ve oturum kaybolursa anonim çevrimiçi hesap kurtarılamaz. E-posta bağlayarak erişiminizi koruyun.';

  @override
  String get onlineAnonymous => 'Anonim çevrimiçi oturum oluştur';

  @override
  String get onlineRefresh => 'Çevrimiçi durumu yenile';

  @override
  String get onlineLink => 'Anonim hesaba e-posta bağla';

  @override
  String get onlineImport => 'Bu yerel profili bağla ve aktar';

  @override
  String get onlineImportPreview =>
      'Yerel kurtarma yedeği oluşturulsun ve bu profil giriş yapılan hesaba bağlansın mı? Mevcut bulut verisi için çakışma seçimi gerekir.';

  @override
  String get onlineNewPassword => 'Kurtarma parolasını belirle';

  @override
  String get onlineAuthenticated => 'Doğrulanmış çevrimiçi oturum';

  @override
  String get onlineOffline =>
      'Çevrimdışı önbellek kimliği; çevrimiçi işlemler kapalı';

  @override
  String get onlineConfirmation => 'E-posta doğrulaması gerekiyor';

  @override
  String get onlineLoading => 'Çevrimiçi kimlik kontrol ediliyor';

  @override
  String get onlineExpired => 'Oturum süresi doldu; yeniden giriş yapın';

  @override
  String get onlineSignedOut => 'Oturum kapalı; yerel ilerleme korunuyor';

  @override
  String get betaPort => 'Beta limanı';

  @override
  String get betaDifficulty => 'Geliştirme zorluğu';

  @override
  String get tutorialSendCargo => 'Erişilebilir yükü eşleşen gemiye gönderin.';

  @override
  String get tutorialMultipleShips =>
      'Hedefi seçmeden önce uygun gemileri karşılaştırın.';

  @override
  String get tutorialCargoSizes =>
      'Yükün kapasite birimlerini ve geminin kapasitesini kontrol edin.';

  @override
  String get tutorialBlockers => 'Erişimi engelleyen fiziksel yükü kaldırın.';

  @override
  String get tutorialMultipleBlockers =>
      'Alttaki yükü kaldırmadan önce bütün fiziksel engelleyicileri temizleyin.';

  @override
  String get tutorialStorage =>
      'Alttaki yüke ulaşmak için geçici depoyu kullanın; eşleşen gemi geldiğinde yükü geri çıkarın.';

  @override
  String get tutorialFifo =>
      'Bir gemiyi tamamlamak sıradaki gemiyi limana getirir.';

  @override
  String get tutorialFuture =>
      'Gecikmeli yükü planlayın ve ayrılmış teslimatının tamamlanmasını bekleyin.';

  @override
  String get tutorialConsequence =>
      'Ortak gemilere ulaşmak için yükü transfer noktasından geçirin.';

  @override
  String get tutorialLinked =>
      'Bağlı grubun erişilebilir bütün üyelerini atomik olarak gönderin.';

  @override
  String get tutorialBalance =>
      'Geminin ağırlık ve bölgesel denge koşullarını koruyun.';

  @override
  String get tutorialTransformation =>
      'Dönüşüm hakkı bütçesi içinde izin verilen bir tarifi uygulayın.';

  @override
  String get tutorialCombined =>
      'Bağlı grupları gecikmeli teslimat rezervasyonlarıyla birlikte yönetin.';

  @override
  String get betaLevel => 'Beta bölüm';

  @override
  String get dailyMissions => 'Günlük görevler';

  @override
  String get dailyPeriod => 'Dönem sonu';

  @override
  String get dailySettlementNotice =>
      'İlerleme Journey veya Endless oturumu bittiğinde kaydedilir. Günler UTC kullanır.';

  @override
  String get dailyCredits => 'kredi';

  @override
  String get dailyClaimed => 'Alındı';

  @override
  String get dailyClaim => 'Ödülü al';

  @override
  String get dailyComplete => 'Tamamlandı';

  @override
  String get dailyProgress => 'Devam ediyor';

  @override
  String get dailyStreak => 'Giriş serisi';

  @override
  String get dailyJourney => 'Journey bölümü tamamla';

  @override
  String get dailyStars => 'Yeni yıldız kazan';

  @override
  String get dailyUnassisted => 'Yardım kullanmadan kazan';

  @override
  String get dailyShips => 'Gemi gönder';

  @override
  String get dailyCargo => 'Cargo yükümlülüklerini tamamla';

  @override
  String get dailyWaves => 'Tek oturumda Endless dalgalarını tamamla';

  @override
  String get dailyScore => 'Endless skoruna ulaş';

  @override
  String get dailyFuture => 'Future Move tamamla';

  @override
  String get dailyLinked => 'Linked Cargo gönder';

  @override
  String get dailyConsequence => 'Alan transferi tamamla';

  @override
  String get dailyBalance => 'Dengeli gemi tamamla';

  @override
  String get dailyTransformation => 'Cargo dönüştür';

  @override
  String get securityReauth =>
      'Hesap kapatma talebinden önce yeniden giriş yapın.';

  @override
  String get securityClosureHeld =>
      'Bulut verileri ve herkese açık profil temizlendi. Finansal haklarınız ve kayıtlarınız korundu; silme talebi inceleme bekliyor.';

  @override
  String get securityClosurePending =>
      'Kapatma talebinden önce mağazadaki bekleyen hesap işlemini sonuçlandırın.';

  @override
  String get introWelcomeTitle => 'Kaptan, hoş geldin!';

  @override
  String get introWelcomeBody =>
      'Rıhtımdaki yükleri gemilere ulaştır. İlk seferinden önce burada deneme yapabilirsin.';

  @override
  String get introLoadTitle => 'Yükle ve yola çıkar';

  @override
  String get introLoadBody =>
      'Yükteki işareti geminin bayrağıyla eşleştir. Tek uygun gemi varsa yük otomatik gider. Dolu ve dengeli gemi yola çıkar.';

  @override
  String get introPlanTitle => 'Her hamleni planla';

  @override
  String get introPlanBody =>
      'Simgelerden birini seç. Yükleri aktar, gemiyi dengele veya zincirli yükleri birlikte gönder. Kaydın değişmez.';

  @override
  String get introWorldTitle => 'Dünyaya açıl';

  @override
  String get introWorldBody =>
      'Farklı limanlarda yeni bulmacalar çöz ve yolculuğunu ilerlet.';

  @override
  String get introModesTitle => 'Kendi rotanı seç';

  @override
  String get introModesBody =>
      'Journey ile dünyayı dolaş veya Endless ile sınırlarını zorla.';

  @override
  String get introNext => 'İleri';

  @override
  String get introStart => 'Başla';

  @override
  String get gameIntroduction => 'Oyun tanıtımı';

  @override
  String get introSail => 'Demir al!';

  @override
  String get introAdventure => 'Maceraya başla!';

  @override
  String get introTapShip => 'Gemiye dokun, dalgaları canlandır.';

  @override
  String get introDemo => 'Tanıtım';

  @override
  String get introSelectPort =>
      'Her işaret ayrı bir liman. Rotayı görmek için birini seç.';

  @override
  String get introPickCargo => 'Mavi elmasa dokun. Bayrağı izle.';

  @override
  String get introWrongCargo => 'Bu turda elmaslı mavi yükü seç.';

  @override
  String get introCargoLoaded => 'İki gemi de yola çıktı!';

  @override
  String get introPracticeDelivered => 'Yük gemiye ulaştı!';

  @override
  String get introTopFirst => 'Üstteki sarı yükü depoya al.';

  @override
  String get introBlockedCargo => 'Bu yük engelli. Önce üst yükü taşı.';

  @override
  String get introPathClear => 'Yol açıldı! Mavi yükü gemiye gönder.';

  @override
  String get introDepot => 'Depo';

  @override
  String get introSelectMode => 'Rotanı tanımak için bir karta dokun.';

  @override
  String get introJourneyDemo =>
      'Journey · Limanlar arasında ilerleyip bulmacalar çöz.';

  @override
  String get introEndlessDemo =>
      'Endless · Yük akışını sürdür, sınırlarını zorla.';

  @override
  String get introGold => 'Şimdi yıldızlı sarı yükü gönder.';

  @override
  String get introStored => 'Mavi yük gitti. Sarı yük depoda bekliyor.';

  @override
  String get introAgain => 'Tekrar dene';

  @override
  String get introLift => 'Yük gemiye gidiyor…';

  @override
  String get introStack => 'Katmanlar';

  @override
  String get introTransfer => 'Aktarım';

  @override
  String get introBalance => 'Denge';

  @override
  String get introConvert => 'Birleştir';

  @override
  String get introDelay => 'Bekle';

  @override
  String get introPracticeA => 'A alanındaki mavi yükü seç.';

  @override
  String get introPracticeB => 'Yeşil oka dokun. Yük aktarma noktasına gider.';

  @override
  String get introPracticeC => 'B alanına geç ve yükü teslim al.';

  @override
  String get introPracticeD => 'Yük artık B alanından kullanılabilir.';

  @override
  String get introEven => 'Ön solda 1 birim var. Diğerini nereye koyarsın?';

  @override
  String get introLeftHeavy => 'Sol taraf ağır. Sağdaki bölgeyi dene.';

  @override
  String get introBowHeavy => 'Ön taraf ağır. Arkayı dene.';

  @override
  String get introBalanced => 'Dengede! Sağ ve sol eşit. Ön ve arka eşit.';

  @override
  String get introPair => 'İki mor ham yükü seç.';

  @override
  String get introPairReady => 'Birleştir düğmesine dokun.';

  @override
  String get introConverted =>
      'İki küçük ham yükten bir uzun kırmızı yük çıktı.';

  @override
  String get introReserve => 'Kum saatli yükü seç. Teslimat bir tur sürer.';

  @override
  String get introWaitOne => 'Yük sırada. Bekle ile bir tur ilerle.';

  @override
  String get introDelivered => 'Bir tur geçti. Yük gemiye ulaştı.';

  @override
  String get introLab => 'Alıştırma';

  @override
  String get introSlotFL => 'Ön sol';

  @override
  String get introSlotFR => 'Ön sağ';

  @override
  String get introSlotRL => 'Arka sol';

  @override
  String get introSlotRR => 'Arka sağ';

  @override
  String get introLinked => 'Bağlı yükler';

  @override
  String get introLinkedPick => 'Zincirli yüklerden birine dokun.';

  @override
  String get introLinkedShip =>
      'İkisi de seçildi. İki boş yeri olan gemiye dokun.';

  @override
  String get introLinkedDone =>
      'İki yük birlikte gitti. Tek tek geri alınamazlar.';

  @override
  String get introPracticeTitle => 'Rıhtımda alıştırma';
}
