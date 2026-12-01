// SDK compatibility delegates; migrate alongside the SDK's split UI packages.
// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get back => 'Back';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get loading => 'Loading';

  @override
  String get ok => 'OK';

  @override
  String get gameCategory => 'HARBOR PUZZLE';

  @override
  String get tagline => 'Set sail. Explore. Solve.';

  @override
  String get loadFailure =>
      'Local data could not be read. Your records are preserved; please try again.';

  @override
  String get retry => 'Try again';

  @override
  String get welcomeTitle => 'Your harbor awaits.';

  @override
  String get harborGuide => 'Explore the harbor';

  @override
  String get continueGuest => 'Continue as guest';

  @override
  String get signIn => 'Sign in';

  @override
  String get createAccount => 'Create account';

  @override
  String get welcomeAccountNotice =>
      'Account features are not available yet.\nStart exploring as a guest.';

  @override
  String get forgotPassword => 'Forgot password';

  @override
  String get authFailed => 'Action could not be completed';

  @override
  String get authFailedMessage =>
      'The account service is currently unavailable. Please try again later.';

  @override
  String get resetSubtitle => 'Find your way back to your account.';

  @override
  String get authSubtitle => 'Say hello to a new journey.';

  @override
  String get username => 'Player name';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get sendReset => 'Send reset link';

  @override
  String get accountSoon => 'Account features coming soon';

  @override
  String get authNotice =>
      'No account service is connected. Sign-in, registration and password reset are unavailable; no email is sent.';

  @override
  String get alreadyAccount => 'Already have an account? Sign in';

  @override
  String get profileTitle => 'Player profile';

  @override
  String get settings => 'Settings';

  @override
  String get yourHarbor => 'YOUR HARBOR';

  @override
  String get menuTagline => 'Chart your course. Solve the harbor.';

  @override
  String get play => 'Play';

  @override
  String get artNotice => 'Harbor illustration · Gameplay is not ready yet';

  @override
  String get endGuest => 'End guest session';

  @override
  String get gameMode => 'Game mode';

  @override
  String get modeSubtitle => 'Which course will you take?';

  @override
  String get journeyDescription => 'A journey to new harbors.';

  @override
  String get endlessDescription => 'Set sail beyond the horizon.';

  @override
  String get gameUnavailable =>
      'Gameplay is not available yet. You cannot start a game at this stage.';

  @override
  String get comingSoon => 'COMING SOON';

  @override
  String get onboardingTrainTitle => 'Collect cargo from trains';

  @override
  String get onboardingTrainDescription =>
      'Manage containers arriving on wagons in the right order.';

  @override
  String get onboardingStorageTitle => 'Use temporary storage wisely';

  @override
  String get onboardingStorageDescription =>
      'Store cargo briefly to rearrange the order.';

  @override
  String get onboardingShipTitle => 'Load the right ships';

  @override
  String get onboardingShipDescription =>
      'Send the right containers to the right ships.';

  @override
  String get onboardingRouteTitle => 'Solve the harbor, plan your route';

  @override
  String get onboardingRouteDescription =>
      'Plan your actions and work out the flow of the harbor.';

  @override
  String get guideHeading => 'HARBOR GUIDE';

  @override
  String get skip => 'Skip';

  @override
  String get readyContinue => 'I\'m ready, continue';

  @override
  String get continueLabel => 'Continue';

  @override
  String get profileSubtitle => 'Make this harbor your own.';

  @override
  String get guestAccount => 'Guest account';

  @override
  String get chooseAvatar => 'Choose avatar';

  @override
  String get saveName => 'Save name';

  @override
  String get accountManagement => 'Account management';

  @override
  String get returnMenu => 'Return to main menu';

  @override
  String get avatarSubtitle => 'Show your seafaring spirit.';

  @override
  String get avatarCaptain => 'Captain';

  @override
  String get avatarSailor => 'Sailor';

  @override
  String get avatarAnchor => 'Anchor';

  @override
  String get avatarShip => 'Ship';

  @override
  String get avatarCompass => 'Compass';

  @override
  String get avatarLighthouse => 'Lighthouse';

  @override
  String get avatarContainer => 'Container';

  @override
  String get avatarCrane => 'Crane';

  @override
  String get accountSubtitle => 'Your guest account on this device.';

  @override
  String get localPlayerId => 'Local player ID';

  @override
  String get localProfileNotice =>
      'Your profile is stored only on this device. Account services and cloud sync are not connected yet.';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get signOut => 'Sign out';

  @override
  String get settingsSubtitle => 'Make your harbor feel like home.';

  @override
  String get soundPreferences => 'Sound preferences';

  @override
  String get soundNotice =>
      'Audio and vibration engines are not connected yet. These options only save your preferences.';

  @override
  String get music => 'Music';

  @override
  String get musicVolume => 'Music volume';

  @override
  String get effects => 'Sound effects';

  @override
  String get effectsVolume => 'Sound effects volume';

  @override
  String get controls => 'Controls';

  @override
  String get vibration => 'Vibration';

  @override
  String get reduceAnimations => 'Reduce animations';

  @override
  String get systemMotionNotice =>
      'Your device\'s reduced-motion preference is always respected.';

  @override
  String get languagePreference => 'Language preference';

  @override
  String get preferredLanguage => 'Preferred language';

  @override
  String get systemLanguage => 'Device language';

  @override
  String get languageNotice => 'Language changes take effect immediately.';

  @override
  String get about => 'About the app';

  @override
  String get localDataManagement => 'Local data management';

  @override
  String get resetSettings => 'Reset settings';

  @override
  String get resetSettingsTitle => 'Reset settings?';

  @override
  String get resetSettingsMessage =>
      'Audio, control and language preferences will return to defaults. Your profile and session will be preserved.';

  @override
  String get resetProfile => 'Reset local profile';

  @override
  String get resetProfileTitle => 'Reset profile?';

  @override
  String get resetProfileMessage =>
      'Your name, avatar and local player ID will be reset. A new local profile will be created. Settings, guide completion and the guest session will be preserved.';

  @override
  String get clearAll => 'Clear all local data';

  @override
  String get clearAllTitle => 'Clear all data?';

  @override
  String get clearAllMessage =>
      'This app\'s profile, preferences, guest session and guide status will be deleted. You will return to welcome. This cannot be undone.';

  @override
  String get reset => 'Reset';

  @override
  String get confirm => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get saveFailed => 'Changes could not be saved';

  @override
  String get saveFailedMessage =>
      'Local storage could not be accessed. No data was changed. Please try again.';

  @override
  String get logoutTitle => 'Sign out?';

  @override
  String get logoutMessage =>
      'You will return to welcome. Your local profile and preferences will be preserved.';

  @override
  String get nameTooShort => 'Enter a player name with at least 2 characters.';

  @override
  String get nameTooLong => 'Player names can contain up to 24 characters.';

  @override
  String get nameControlCharacters =>
      'Player names cannot contain control characters.';

  @override
  String get invalidEmail => 'Enter a valid email address.';

  @override
  String get shortPassword => 'Passwords must contain at least 8 characters.';

  @override
  String get passwordMismatch => 'Passwords do not match.';

  @override
  String get selectChapters => 'View chapters';

  @override
  String get chapterSelection => 'Chapter selection';

  @override
  String get chapterSubtitle => 'New harbors will appear here.';

  @override
  String get noChaptersTitle => 'No chapters yet';

  @override
  String get noChaptersMessage =>
      'Real chapter content has not been added yet. Chapters will be listed here when they are ready.';

  @override
  String get returnModes => 'Return to mode selection';

  @override
  String get startGame => 'Start game';

  @override
  String get journeyDetail =>
      'Explore new harbors with Journey. When real chapters are added, you will find them in the chapter list.';

  @override
  String get endlessDetail =>
      'A separate course is being prepared for Endless. Gameplay for this mode has not been developed yet.';

  @override
  String get helpCenter => 'Help center';

  @override
  String get helpSubtitle => 'Find your way around your harbor.';

  @override
  String get aboutGame => 'About the game';

  @override
  String get gameDescription =>
      'Sail & Solve is a nautical harbor puzzle game.';

  @override
  String get developmentNotice =>
      'This app is in development. Gameplay and real chapter content are not ready yet.';

  @override
  String get guestQuestion => 'What is a guest account?';

  @override
  String get guestAnswer =>
      'Explore the app without registering. Your profile is stored on this device; signing out does not delete it.';

  @override
  String get offlineQuestion => 'Can I use it offline?';

  @override
  String get offlineAnswer =>
      'You can manage your profile and preferences offline in the installed app. The web version may need a connection for its initial load. There is no playable game yet.';

  @override
  String get storageQuestion => 'How is my profile stored?';

  @override
  String get storageAnswer =>
      'Your player ID, name, avatar and preferences are stored only in local app storage. There is no cloud backup. Clearing browser data or uninstalling the app may delete these records.';

  @override
  String get settingsQuestion => 'How do I change settings?';

  @override
  String get settingsAnswer =>
      'Open Settings from the main menu. Language and reduced-motion choices apply immediately. Audio and vibration options are currently only saved.';

  @override
  String get resetQuestion => 'How do I reset local data?';

  @override
  String get resetAnswer =>
      'Use Local data management in Settings. Reset settings, the profile or all app data separately. You will be asked to confirm first.';

  @override
  String get accountQuestion => 'Are real account features available?';

  @override
  String get accountAnswer =>
      'Sign-in, registration and password reset are disabled because no service is connected. No email is sent and no passwords or access tokens are stored.';

  @override
  String get faq => 'Frequently asked questions';

  @override
  String get playQuestion => 'Why can\'t I start a game?';

  @override
  String get playAnswer =>
      'Only the app screens and navigation are ready at this stage. Gameplay modes and real chapters will be developed in later phases.';

  @override
  String get licenses => 'Open-source licenses';

  @override
  String playerGreeting(String name) {
    return '$name\nGuest player';
  }

  @override
  String avatarLabel(String name) {
    return '$name avatar';
  }

  @override
  String onboardingStep(int current, int total) {
    return 'Guide $current of $total';
  }

  @override
  String onboardingBadge(int step) {
    return '0$step / EXPLORE THE HARBOR';
  }

  @override
  String volumeValue(String label, int value) {
    return '$label: $value%';
  }

  @override
  String percentValue(int value) {
    return '$value percent';
  }

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';
}
