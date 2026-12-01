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
  String get artNotice => 'Liman illüstrasyonu · Oyun henüz hazır değil';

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
  String get gameUnavailable =>
      'Modlar henüz geliştirilmedi. Oyun şu anda başlatılamaz.';

  @override
  String get comingSoon => 'YAKINDA';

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
      'Ses ve titreşim motoru henüz bağlı değil. Bu seçenekler yalnızca tercihlerini kaydeder.';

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
      'Endless için ayrı bir rota hazırlanıyor. Modun oynanışı henüz geliştirilmedi.';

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
      'Uygulama geliştirme aşamasındadır. Oynanış ve gerçek bölüm içerikleri henüz hazır değildir.';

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
}
