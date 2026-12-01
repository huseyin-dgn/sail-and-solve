// SDK compatibility delegates; migrate alongside the SDK's split UI packages.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @gameCategory.
  ///
  /// In en, this message translates to:
  /// **'HARBOR PUZZLE'**
  String get gameCategory;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Set sail. Explore. Solve.'**
  String get tagline;

  /// No description provided for @loadFailure.
  ///
  /// In en, this message translates to:
  /// **'Local data could not be read. Your records are preserved; please try again.'**
  String get loadFailure;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your harbor awaits.'**
  String get welcomeTitle;

  /// No description provided for @harborGuide.
  ///
  /// In en, this message translates to:
  /// **'Explore the harbor'**
  String get harborGuide;

  /// No description provided for @continueGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue as guest'**
  String get continueGuest;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @welcomeAccountNotice.
  ///
  /// In en, this message translates to:
  /// **'Account features are not available yet.\nStart exploring as a guest.'**
  String get welcomeAccountNotice;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get forgotPassword;

  /// No description provided for @authFailed.
  ///
  /// In en, this message translates to:
  /// **'Action could not be completed'**
  String get authFailed;

  /// No description provided for @authFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'The account service is currently unavailable. Please try again later.'**
  String get authFailedMessage;

  /// No description provided for @resetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find your way back to your account.'**
  String get resetSubtitle;

  /// No description provided for @authSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Say hello to a new journey.'**
  String get authSubtitle;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Player name'**
  String get username;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @sendReset.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get sendReset;

  /// No description provided for @accountSoon.
  ///
  /// In en, this message translates to:
  /// **'Account features coming soon'**
  String get accountSoon;

  /// No description provided for @authNotice.
  ///
  /// In en, this message translates to:
  /// **'No account service is connected. Sign-in, registration and password reset are unavailable; no email is sent.'**
  String get authNotice;

  /// No description provided for @alreadyAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get alreadyAccount;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Player profile'**
  String get profileTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @yourHarbor.
  ///
  /// In en, this message translates to:
  /// **'YOUR HARBOR'**
  String get yourHarbor;

  /// No description provided for @menuTagline.
  ///
  /// In en, this message translates to:
  /// **'Chart your course. Solve the harbor.'**
  String get menuTagline;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @artNotice.
  ///
  /// In en, this message translates to:
  /// **'Harbor illustration · Gameplay is not ready yet'**
  String get artNotice;

  /// No description provided for @endGuest.
  ///
  /// In en, this message translates to:
  /// **'End guest session'**
  String get endGuest;

  /// No description provided for @gameMode.
  ///
  /// In en, this message translates to:
  /// **'Game mode'**
  String get gameMode;

  /// No description provided for @modeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which course will you take?'**
  String get modeSubtitle;

  /// No description provided for @journeyDescription.
  ///
  /// In en, this message translates to:
  /// **'A journey to new harbors.'**
  String get journeyDescription;

  /// No description provided for @endlessDescription.
  ///
  /// In en, this message translates to:
  /// **'Set sail beyond the horizon.'**
  String get endlessDescription;

  /// No description provided for @gameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Gameplay is not available yet. You cannot start a game at this stage.'**
  String get gameUnavailable;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'COMING SOON'**
  String get comingSoon;

  /// No description provided for @onboardingTrainTitle.
  ///
  /// In en, this message translates to:
  /// **'Collect cargo from trains'**
  String get onboardingTrainTitle;

  /// No description provided for @onboardingTrainDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage containers arriving on wagons in the right order.'**
  String get onboardingTrainDescription;

  /// No description provided for @onboardingStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Use temporary storage wisely'**
  String get onboardingStorageTitle;

  /// No description provided for @onboardingStorageDescription.
  ///
  /// In en, this message translates to:
  /// **'Store cargo briefly to rearrange the order.'**
  String get onboardingStorageDescription;

  /// No description provided for @onboardingShipTitle.
  ///
  /// In en, this message translates to:
  /// **'Load the right ships'**
  String get onboardingShipTitle;

  /// No description provided for @onboardingShipDescription.
  ///
  /// In en, this message translates to:
  /// **'Send the right containers to the right ships.'**
  String get onboardingShipDescription;

  /// No description provided for @onboardingRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Solve the harbor, plan your route'**
  String get onboardingRouteTitle;

  /// No description provided for @onboardingRouteDescription.
  ///
  /// In en, this message translates to:
  /// **'Plan your actions and work out the flow of the harbor.'**
  String get onboardingRouteDescription;

  /// No description provided for @guideHeading.
  ///
  /// In en, this message translates to:
  /// **'HARBOR GUIDE'**
  String get guideHeading;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @readyContinue.
  ///
  /// In en, this message translates to:
  /// **'I\'m ready, continue'**
  String get readyContinue;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @profileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Make this harbor your own.'**
  String get profileSubtitle;

  /// No description provided for @guestAccount.
  ///
  /// In en, this message translates to:
  /// **'Guest account'**
  String get guestAccount;

  /// No description provided for @chooseAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose avatar'**
  String get chooseAvatar;

  /// No description provided for @saveName.
  ///
  /// In en, this message translates to:
  /// **'Save name'**
  String get saveName;

  /// No description provided for @accountManagement.
  ///
  /// In en, this message translates to:
  /// **'Account management'**
  String get accountManagement;

  /// No description provided for @returnMenu.
  ///
  /// In en, this message translates to:
  /// **'Return to main menu'**
  String get returnMenu;

  /// No description provided for @avatarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show your seafaring spirit.'**
  String get avatarSubtitle;

  /// No description provided for @avatarCaptain.
  ///
  /// In en, this message translates to:
  /// **'Captain'**
  String get avatarCaptain;

  /// No description provided for @avatarSailor.
  ///
  /// In en, this message translates to:
  /// **'Sailor'**
  String get avatarSailor;

  /// No description provided for @avatarAnchor.
  ///
  /// In en, this message translates to:
  /// **'Anchor'**
  String get avatarAnchor;

  /// No description provided for @avatarShip.
  ///
  /// In en, this message translates to:
  /// **'Ship'**
  String get avatarShip;

  /// No description provided for @avatarCompass.
  ///
  /// In en, this message translates to:
  /// **'Compass'**
  String get avatarCompass;

  /// No description provided for @avatarLighthouse.
  ///
  /// In en, this message translates to:
  /// **'Lighthouse'**
  String get avatarLighthouse;

  /// No description provided for @avatarContainer.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get avatarContainer;

  /// No description provided for @avatarCrane.
  ///
  /// In en, this message translates to:
  /// **'Crane'**
  String get avatarCrane;

  /// No description provided for @accountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your guest account on this device.'**
  String get accountSubtitle;

  /// No description provided for @localPlayerId.
  ///
  /// In en, this message translates to:
  /// **'Local player ID'**
  String get localPlayerId;

  /// No description provided for @localProfileNotice.
  ///
  /// In en, this message translates to:
  /// **'Your profile is stored only on this device. Account services and cloud sync are not connected yet.'**
  String get localProfileNotice;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @settingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Make your harbor feel like home.'**
  String get settingsSubtitle;

  /// No description provided for @soundPreferences.
  ///
  /// In en, this message translates to:
  /// **'Sound preferences'**
  String get soundPreferences;

  /// No description provided for @soundNotice.
  ///
  /// In en, this message translates to:
  /// **'Audio and vibration engines are not connected yet. These options only save your preferences.'**
  String get soundNotice;

  /// No description provided for @music.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get music;

  /// No description provided for @musicVolume.
  ///
  /// In en, this message translates to:
  /// **'Music volume'**
  String get musicVolume;

  /// No description provided for @effects.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get effects;

  /// No description provided for @effectsVolume.
  ///
  /// In en, this message translates to:
  /// **'Sound effects volume'**
  String get effectsVolume;

  /// No description provided for @controls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get controls;

  /// No description provided for @vibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get vibration;

  /// No description provided for @reduceAnimations.
  ///
  /// In en, this message translates to:
  /// **'Reduce animations'**
  String get reduceAnimations;

  /// No description provided for @systemMotionNotice.
  ///
  /// In en, this message translates to:
  /// **'Your device\'s reduced-motion preference is always respected.'**
  String get systemMotionNotice;

  /// No description provided for @languagePreference.
  ///
  /// In en, this message translates to:
  /// **'Language preference'**
  String get languagePreference;

  /// No description provided for @preferredLanguage.
  ///
  /// In en, this message translates to:
  /// **'Preferred language'**
  String get preferredLanguage;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get systemLanguage;

  /// No description provided for @languageNotice.
  ///
  /// In en, this message translates to:
  /// **'Language changes take effect immediately.'**
  String get languageNotice;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About the app'**
  String get about;

  /// No description provided for @localDataManagement.
  ///
  /// In en, this message translates to:
  /// **'Local data management'**
  String get localDataManagement;

  /// No description provided for @resetSettings.
  ///
  /// In en, this message translates to:
  /// **'Reset settings'**
  String get resetSettings;

  /// No description provided for @resetSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset settings?'**
  String get resetSettingsTitle;

  /// No description provided for @resetSettingsMessage.
  ///
  /// In en, this message translates to:
  /// **'Audio, control and language preferences will return to defaults. Your profile and session will be preserved.'**
  String get resetSettingsMessage;

  /// No description provided for @resetProfile.
  ///
  /// In en, this message translates to:
  /// **'Reset local profile'**
  String get resetProfile;

  /// No description provided for @resetProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset profile?'**
  String get resetProfileTitle;

  /// No description provided for @resetProfileMessage.
  ///
  /// In en, this message translates to:
  /// **'Your name, avatar and local player ID will be reset. A new local profile will be created. Settings, guide completion and the guest session will be preserved.'**
  String get resetProfileMessage;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all local data'**
  String get clearAll;

  /// No description provided for @clearAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all data?'**
  String get clearAllTitle;

  /// No description provided for @clearAllMessage.
  ///
  /// In en, this message translates to:
  /// **'This app\'s profile, preferences, guest session and guide status will be deleted. You will return to welcome. This cannot be undone.'**
  String get clearAllMessage;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Changes could not be saved'**
  String get saveFailed;

  /// No description provided for @saveFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Local storage could not be accessed. No data was changed. Please try again.'**
  String get saveFailedMessage;

  /// No description provided for @logoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get logoutTitle;

  /// No description provided for @logoutMessage.
  ///
  /// In en, this message translates to:
  /// **'You will return to welcome. Your local profile and preferences will be preserved.'**
  String get logoutMessage;

  /// No description provided for @nameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Enter a player name with at least 2 characters.'**
  String get nameTooShort;

  /// No description provided for @nameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Player names can contain up to 24 characters.'**
  String get nameTooLong;

  /// No description provided for @nameControlCharacters.
  ///
  /// In en, this message translates to:
  /// **'Player names cannot contain control characters.'**
  String get nameControlCharacters;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get invalidEmail;

  /// No description provided for @shortPassword.
  ///
  /// In en, this message translates to:
  /// **'Passwords must contain at least 8 characters.'**
  String get shortPassword;

  /// No description provided for @passwordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwordMismatch;

  /// No description provided for @selectChapters.
  ///
  /// In en, this message translates to:
  /// **'View chapters'**
  String get selectChapters;

  /// No description provided for @chapterSelection.
  ///
  /// In en, this message translates to:
  /// **'Chapter selection'**
  String get chapterSelection;

  /// No description provided for @chapterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New harbors will appear here.'**
  String get chapterSubtitle;

  /// No description provided for @noChaptersTitle.
  ///
  /// In en, this message translates to:
  /// **'No chapters yet'**
  String get noChaptersTitle;

  /// No description provided for @noChaptersMessage.
  ///
  /// In en, this message translates to:
  /// **'Real chapter content has not been added yet. Chapters will be listed here when they are ready.'**
  String get noChaptersMessage;

  /// No description provided for @returnModes.
  ///
  /// In en, this message translates to:
  /// **'Return to mode selection'**
  String get returnModes;

  /// No description provided for @startGame.
  ///
  /// In en, this message translates to:
  /// **'Start game'**
  String get startGame;

  /// No description provided for @journeyDetail.
  ///
  /// In en, this message translates to:
  /// **'Explore new harbors with Journey. When real chapters are added, you will find them in the chapter list.'**
  String get journeyDetail;

  /// No description provided for @endlessDetail.
  ///
  /// In en, this message translates to:
  /// **'A separate course is being prepared for Endless. Gameplay for this mode has not been developed yet.'**
  String get endlessDetail;

  /// No description provided for @helpCenter.
  ///
  /// In en, this message translates to:
  /// **'Help center'**
  String get helpCenter;

  /// No description provided for @helpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find your way around your harbor.'**
  String get helpSubtitle;

  /// No description provided for @aboutGame.
  ///
  /// In en, this message translates to:
  /// **'About the game'**
  String get aboutGame;

  /// No description provided for @gameDescription.
  ///
  /// In en, this message translates to:
  /// **'Sail & Solve is a nautical harbor puzzle game.'**
  String get gameDescription;

  /// No description provided for @developmentNotice.
  ///
  /// In en, this message translates to:
  /// **'This app is in development. Gameplay and real chapter content are not ready yet.'**
  String get developmentNotice;

  /// No description provided for @guestQuestion.
  ///
  /// In en, this message translates to:
  /// **'What is a guest account?'**
  String get guestQuestion;

  /// No description provided for @guestAnswer.
  ///
  /// In en, this message translates to:
  /// **'Explore the app without registering. Your profile is stored on this device; signing out does not delete it.'**
  String get guestAnswer;

  /// No description provided for @offlineQuestion.
  ///
  /// In en, this message translates to:
  /// **'Can I use it offline?'**
  String get offlineQuestion;

  /// No description provided for @offlineAnswer.
  ///
  /// In en, this message translates to:
  /// **'You can manage your profile and preferences offline in the installed app. The web version may need a connection for its initial load. There is no playable game yet.'**
  String get offlineAnswer;

  /// No description provided for @storageQuestion.
  ///
  /// In en, this message translates to:
  /// **'How is my profile stored?'**
  String get storageQuestion;

  /// No description provided for @storageAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your player ID, name, avatar and preferences are stored only in local app storage. There is no cloud backup. Clearing browser data or uninstalling the app may delete these records.'**
  String get storageAnswer;

  /// No description provided for @settingsQuestion.
  ///
  /// In en, this message translates to:
  /// **'How do I change settings?'**
  String get settingsQuestion;

  /// No description provided for @settingsAnswer.
  ///
  /// In en, this message translates to:
  /// **'Open Settings from the main menu. Language and reduced-motion choices apply immediately. Audio and vibration options are currently only saved.'**
  String get settingsAnswer;

  /// No description provided for @resetQuestion.
  ///
  /// In en, this message translates to:
  /// **'How do I reset local data?'**
  String get resetQuestion;

  /// No description provided for @resetAnswer.
  ///
  /// In en, this message translates to:
  /// **'Use Local data management in Settings. Reset settings, the profile or all app data separately. You will be asked to confirm first.'**
  String get resetAnswer;

  /// No description provided for @accountQuestion.
  ///
  /// In en, this message translates to:
  /// **'Are real account features available?'**
  String get accountQuestion;

  /// No description provided for @accountAnswer.
  ///
  /// In en, this message translates to:
  /// **'Sign-in, registration and password reset are disabled because no service is connected. No email is sent and no passwords or access tokens are stored.'**
  String get accountAnswer;

  /// No description provided for @faq.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked questions'**
  String get faq;

  /// No description provided for @playQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why can\'t I start a game?'**
  String get playQuestion;

  /// No description provided for @playAnswer.
  ///
  /// In en, this message translates to:
  /// **'Only the app screens and navigation are ready at this stage. Gameplay modes and real chapters will be developed in later phases.'**
  String get playAnswer;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get licenses;

  /// No description provided for @playerGreeting.
  ///
  /// In en, this message translates to:
  /// **'{name}\nGuest player'**
  String playerGreeting(String name);

  /// No description provided for @avatarLabel.
  ///
  /// In en, this message translates to:
  /// **'{name} avatar'**
  String avatarLabel(String name);

  /// No description provided for @onboardingStep.
  ///
  /// In en, this message translates to:
  /// **'Guide {current} of {total}'**
  String onboardingStep(int current, int total);

  /// No description provided for @onboardingBadge.
  ///
  /// In en, this message translates to:
  /// **'0{step} / EXPLORE THE HARBOR'**
  String onboardingBadge(int step);

  /// No description provided for @volumeValue.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}%'**
  String volumeValue(String label, int value);

  /// No description provided for @percentValue.
  ///
  /// In en, this message translates to:
  /// **'{value} percent'**
  String percentValue(int value);

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @languageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
