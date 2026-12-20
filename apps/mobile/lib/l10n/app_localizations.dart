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

  /// No description provided for @storeTitle.
  ///
  /// In en, this message translates to:
  /// **'Store · development'**
  String get storeTitle;

  /// No description provided for @storeDeletionNotice.
  ///
  /// In en, this message translates to:
  /// **'Accounts with financial intents or receipts require a retention/refund review before deletion. Pending rights are preserved; automated financial account closure is unavailable.'**
  String get storeDeletionNotice;

  /// No description provided for @storeHint.
  ///
  /// In en, this message translates to:
  /// **'Existing Endless hint'**
  String get storeHint;

  /// No description provided for @storeHintSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Hint: {cargo} → {target}'**
  String storeHintSuggestion(String cargo, String target);

  /// No description provided for @storeHintPrepared.
  ///
  /// In en, this message translates to:
  /// **'The existing engine prepared a legal hint for this board.'**
  String get storeHintPrepared;

  /// No description provided for @storeCreditPack.
  ///
  /// In en, this message translates to:
  /// **'Development credit pack · native store unavailable'**
  String get storeCreditPack;

  /// No description provided for @storeRewarded.
  ///
  /// In en, this message translates to:
  /// **'Optional rewarded ad · unavailable'**
  String get storeRewarded;

  /// No description provided for @storeOtherHelp.
  ///
  /// In en, this message translates to:
  /// **'Other helpers · unsupported'**
  String get storeOtherHelp;

  /// No description provided for @storePersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal offline credits'**
  String get storePersonal;

  /// No description provided for @storeVerified.
  ///
  /// In en, this message translates to:
  /// **'Server development credits'**
  String get storeVerified;

  /// No description provided for @storeTrust.
  ///
  /// In en, this message translates to:
  /// **'Same currency, separate sources. Personal saves cannot create server credits. Neither balance is usable in ranked play.'**
  String get storeTrust;

  /// No description provided for @storeLinkRequirement.
  ///
  /// In en, this message translates to:
  /// **'Before using a server hint, explicitly link or restore this account\'s personal profile and save a cloud backup. This does not credit the server balance. Open a normal run afterward.'**
  String get storeLinkRequirement;

  /// No description provided for @storeOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Personal hint · {price} credits · up to {limit} per run'**
  String storeOfflineHint(int price, int limit);

  /// No description provided for @storeOpenRun.
  ///
  /// In en, this message translates to:
  /// **'Open normal Endless to use an existing hint'**
  String get storeOpenRun;

  /// No description provided for @storeBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy server hint entitlement · {price} credits'**
  String storeBuy(int price);

  /// No description provided for @storeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm this development purchase? Free hints remain available. Server credits do not change the personal wallet.'**
  String get storeConfirm;

  /// No description provided for @storeUse.
  ///
  /// In en, this message translates to:
  /// **'Use entitlement in this personal run'**
  String get storeUse;

  /// No description provided for @storeRecover.
  ///
  /// In en, this message translates to:
  /// **'Recover pending hint · restore prepared run'**
  String get storeRecover;

  /// No description provided for @storeRecoveryNotice.
  ///
  /// In en, this message translates to:
  /// **'Restore the exact prepared personal run after server authorization? The previous local copy is backed up. No new entitlement is issued.'**
  String get storeRecoveryNotice;

  /// No description provided for @storeRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh server history'**
  String get storeRefresh;

  /// No description provided for @storeRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry the same purchase'**
  String get storeRetry;

  /// No description provided for @storeHistory.
  ///
  /// In en, this message translates to:
  /// **'Server transactions and entitlements'**
  String get storeHistory;

  /// No description provided for @storeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get storeAvailable;

  /// No description provided for @storeConsumed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get storeConsumed;

  /// No description provided for @storeReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get storeReversed;

  /// No description provided for @storeCreditEntry.
  ///
  /// In en, this message translates to:
  /// **'Development server credit'**
  String get storeCreditEntry;

  /// No description provided for @storeDebitEntry.
  ///
  /// In en, this message translates to:
  /// **'Hint purchase'**
  String get storeDebitEntry;

  /// No description provided for @storeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Online store unavailable. Normal offline play continues.'**
  String get storeUnavailable;

  /// No description provided for @storePending.
  ///
  /// In en, this message translates to:
  /// **'Pending or retry required. No success until durable confirmation.'**
  String get storePending;

  /// No description provided for @storeCommitted.
  ///
  /// In en, this message translates to:
  /// **'Committed. Receipt saved by the server.'**
  String get storeCommitted;

  /// No description provided for @storeInsufficient.
  ///
  /// In en, this message translates to:
  /// **'Insufficient server credits. Your personal balance is unchanged.'**
  String get storeInsufficient;

  /// No description provided for @storeProviderNotice.
  ///
  /// In en, this message translates to:
  /// **'Real payments and ad requests are disabled. Provider accounts, verification, consent, capacity and platform tests are required before release.'**
  String get storeProviderNotice;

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
  /// **'Harbor illustration'**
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
  /// **'Choose Journey or Endless to start playing.'**
  String get gameUnavailable;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'PLAY'**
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
  /// **'Development audio. Playback begins after your first interaction; vibration depends on your device.'**
  String get soundNotice;

  /// No description provided for @masterMute.
  ///
  /// In en, this message translates to:
  /// **'Mute all audio'**
  String get masterMute;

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
  /// **'Keep the harbor moving with renewing cargo and ships. Save your run and continue later.'**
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
  /// **'Development version. Gameplay is available with development levels; production content is still being prepared.'**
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

  /// No description provided for @progressLevel.
  ///
  /// In en, this message translates to:
  /// **'Player level'**
  String get progressLevel;

  /// No description provided for @progressXp.
  ///
  /// In en, this message translates to:
  /// **'Total XP'**
  String get progressXp;

  /// No description provided for @progressCurrency.
  ///
  /// In en, this message translates to:
  /// **'Game currency'**
  String get progressCurrency;

  /// No description provided for @progressAchievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get progressAchievements;

  /// No description provided for @progressRewards.
  ///
  /// In en, this message translates to:
  /// **'Rewards'**
  String get progressRewards;

  /// No description provided for @progressRecords.
  ///
  /// In en, this message translates to:
  /// **'Personal records and recent runs'**
  String get progressRecords;

  /// No description provided for @progressScore.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get progressScore;

  /// No description provided for @progressNewRecord.
  ///
  /// In en, this message translates to:
  /// **'New personal record'**
  String get progressNewRecord;

  /// No description provided for @progressPreviousRecord.
  ///
  /// In en, this message translates to:
  /// **'Previous record'**
  String get progressPreviousRecord;

  /// No description provided for @progressClaim.
  ///
  /// In en, this message translates to:
  /// **'Claim reward'**
  String get progressClaim;

  /// No description provided for @progressClaimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get progressClaimed;

  /// No description provided for @progressHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden achievement'**
  String get progressHidden;

  /// No description provided for @progressDevelopment.
  ///
  /// In en, this message translates to:
  /// **'Development policy; values are not final.'**
  String get progressDevelopment;

  /// No description provided for @progressSaveError.
  ///
  /// In en, this message translates to:
  /// **'Progress could not be saved. Retry.'**
  String get progressSaveError;

  /// No description provided for @progressPurchaseError.
  ///
  /// In en, this message translates to:
  /// **'Purchase unavailable or insufficient balance. Nothing was charged.'**
  String get progressPurchaseError;

  /// No description provided for @progressPurchaseSuccess.
  ///
  /// In en, this message translates to:
  /// **'Hint purchased and saved.'**
  String get progressPurchaseSuccess;

  /// No description provided for @progressBuyHint.
  ///
  /// In en, this message translates to:
  /// **'Development hint: {price} currency'**
  String progressBuyHint(int price);

  /// No description provided for @progressRewardTotals.
  ///
  /// In en, this message translates to:
  /// **'+{xp} XP / +{currency} currency'**
  String progressRewardTotals(int xp, int currency);

  /// No description provided for @progressNext.
  ///
  /// In en, this message translates to:
  /// **'{xp} XP to the next level'**
  String progressNext(int xp);

  /// No description provided for @progressMaximum.
  ///
  /// In en, this message translates to:
  /// **'Maximum configured level reached'**
  String get progressMaximum;

  /// No description provided for @progressConfirmPurchase.
  ///
  /// In en, this message translates to:
  /// **'Spend {price} currency for a legal hint? Free hint rights remain available.'**
  String progressConfirmPurchase(int price);

  /// No description provided for @progressAchievementName.
  ///
  /// In en, this message translates to:
  /// **'{code, select, achievement_first{First voyage} achievement_three{Three stars} achievement_port{Harbor complete} achievement_cargo{Cargo obligations} achievement_ships{Ships departed} achievement_waves{Endless waves} achievement_future{Future Move completed} achievement_consequence{Area transfer} achievement_linked{Linked Cargo transfer} achievement_balance{Balanced ship completed} achievement_transformation{Cargo transformed} achievement_unassisted{Unassisted victory} achievement_level{Player level milestone} other{Achievement}}'**
  String progressAchievementName(String code);

  /// No description provided for @progressAchievementDescription.
  ///
  /// In en, this message translates to:
  /// **'{code, select, achievement_first_description{Complete your first Journey level.} achievement_three_description{Earn three real stars in a level.} achievement_port_description{Complete all required verified levels in a harbor.} achievement_cargo_description{Complete cargo obligations; transformed roots count once.} achievement_ships_description{Dispatch ships in completed results.} achievement_waves_description{Reach the target waves in one Endless run.} achievement_future_description{Complete a Future Move; scheduling alone does not count.} achievement_consequence_description{Complete a valid transfer between areas.} achievement_linked_description{Complete an atomic Linked Cargo transfer.} achievement_balance_description{Dispatch a ship satisfying its balance rules.} achievement_transformation_description{Complete a valid cargo transformation.} achievement_unassisted_description{Win without help, Undo or checkpoint restore.} achievement_level_description{Reach the configured player level milestone.} other{}}'**
  String progressAchievementDescription(String code);

  /// No description provided for @betaContent.
  ///
  /// In en, this message translates to:
  /// **'Beta content'**
  String get betaContent;

  /// No description provided for @onlineAccount.
  ///
  /// In en, this message translates to:
  /// **'Online account'**
  String get onlineAccount;

  /// No description provided for @onlineDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete online account'**
  String get onlineDelete;

  /// No description provided for @onlineDeleteNotice.
  ///
  /// In en, this message translates to:
  /// **'Request closure, clear cloud data and public profile, and stop online transactions? Financial records and rights are retained; deletion may await review. Local gameplay data stays on this device.'**
  String get onlineDeleteNotice;

  /// No description provided for @rankedTitle.
  ///
  /// In en, this message translates to:
  /// **'Verified Endless beta'**
  String get rankedTitle;

  /// No description provided for @rankedNotice.
  ///
  /// In en, this message translates to:
  /// **'Optional finite 12-cargo ranked run. No assistance, time scoring, XP or credit rewards. Personal offline records and private cloud backups are separate from verified scores.'**
  String get rankedNotice;

  /// No description provided for @rankedRequiresAccount.
  ///
  /// In en, this message translates to:
  /// **'A confirmed permanent online account and configured replay server are required. Normal Endless remains playable offline.'**
  String get rankedRequiresAccount;

  /// No description provided for @rankedStart.
  ///
  /// In en, this message translates to:
  /// **'Start server-issued ranked run'**
  String get rankedStart;

  /// No description provided for @rankedRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry pending ranked submission'**
  String get rankedRetry;

  /// No description provided for @rankedDiscard.
  ///
  /// In en, this message translates to:
  /// **'Leave ranked run'**
  String get rankedDiscard;

  /// No description provided for @rankedRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh verified leaderboard'**
  String get rankedRefresh;

  /// No description provided for @rankedOwn.
  ///
  /// In en, this message translates to:
  /// **'Verified best score'**
  String get rankedOwn;

  /// No description provided for @rankedGoal.
  ///
  /// In en, this message translates to:
  /// **'Ranked cargo goal'**
  String get rankedGoal;

  /// No description provided for @rankedSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for server verification'**
  String get rankedSubmit;

  /// No description provided for @rankedVerified.
  ///
  /// In en, this message translates to:
  /// **'Server verified'**
  String get rankedVerified;

  /// No description provided for @rankedRejected.
  ///
  /// In en, this message translates to:
  /// **'Server rejected this replay'**
  String get rankedRejected;

  /// No description provided for @rankedPending.
  ///
  /// In en, this message translates to:
  /// **'Verification pending; retry within the server expiry window'**
  String get rankedPending;

  /// No description provided for @cloudSave.
  ///
  /// In en, this message translates to:
  /// **'Private cloud backup'**
  String get cloudSave;

  /// No description provided for @cloudLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last successful sync (UTC)'**
  String get cloudLastSync;

  /// No description provided for @cloudLocal.
  ///
  /// In en, this message translates to:
  /// **'Local copy'**
  String get cloudLocal;

  /// No description provided for @cloudRemote.
  ///
  /// In en, this message translates to:
  /// **'Cloud copy'**
  String get cloudRemote;

  /// No description provided for @cloudSync.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get cloudSync;

  /// No description provided for @cloudChooseLocal.
  ///
  /// In en, this message translates to:
  /// **'Use this local copy'**
  String get cloudChooseLocal;

  /// No description provided for @cloudRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore cloud copy'**
  String get cloudRestore;

  /// No description provided for @cloudConflictNotice.
  ///
  /// In en, this message translates to:
  /// **'Keep the selected copy without merging credits or receipts. A local recovery backup is retained. Restoring replaces this profile\'s progress and invalidates any active game session. Continue?'**
  String get cloudConflictNotice;

  /// No description provided for @cloudSynced.
  ///
  /// In en, this message translates to:
  /// **'Cloud backup saved'**
  String get cloudSynced;

  /// No description provided for @cloudSyncing.
  ///
  /// In en, this message translates to:
  /// **'Saving cloud backup'**
  String get cloudSyncing;

  /// No description provided for @cloudConflict.
  ///
  /// In en, this message translates to:
  /// **'Two copies differ. Choose which one to keep.'**
  String get cloudConflict;

  /// No description provided for @cloudPending.
  ///
  /// In en, this message translates to:
  /// **'Local changes pending'**
  String get cloudPending;

  /// No description provided for @cloudOversized.
  ///
  /// In en, this message translates to:
  /// **'Backup exceeds the 2 MiB limit; local play is preserved.'**
  String get cloudOversized;

  /// No description provided for @cloudQuota.
  ///
  /// In en, this message translates to:
  /// **'Exact operation history is full. Local play remains available; archival requires a future safe migration.'**
  String get cloudQuota;

  /// No description provided for @cloudRetry.
  ///
  /// In en, this message translates to:
  /// **'Service busy or unavailable; bounded retry is scheduled.'**
  String get cloudRetry;

  /// No description provided for @cloudReady.
  ///
  /// In en, this message translates to:
  /// **'Local play is available. Import this profile or restore your existing private backup.'**
  String get cloudReady;

  /// No description provided for @onlineUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Online services are not configured. Local play remains available.'**
  String get onlineUnavailable;

  /// No description provided for @onlineCheckAccount.
  ///
  /// In en, this message translates to:
  /// **'Check your account status and, when required, confirm your email using the link sent to you.'**
  String get onlineCheckAccount;

  /// No description provided for @onlinePrivateNotice.
  ///
  /// In en, this message translates to:
  /// **'Cloud saves are private personal backups. Offline XP, credits and scores are not verified online rewards or leaderboard proof.'**
  String get onlinePrivateNotice;

  /// No description provided for @onlineAnonymousWarning.
  ///
  /// In en, this message translates to:
  /// **'An anonymous online account cannot be recovered if this device and session are lost. Link an email to keep access.'**
  String get onlineAnonymousWarning;

  /// No description provided for @onlineAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Create anonymous online session'**
  String get onlineAnonymous;

  /// No description provided for @onlineRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh online status'**
  String get onlineRefresh;

  /// No description provided for @onlineLink.
  ///
  /// In en, this message translates to:
  /// **'Link email to anonymous account'**
  String get onlineLink;

  /// No description provided for @onlineImport.
  ///
  /// In en, this message translates to:
  /// **'Bind and import this local profile'**
  String get onlineImport;

  /// No description provided for @onlineImportPreview.
  ///
  /// In en, this message translates to:
  /// **'Keep a local recovery backup and bind this profile to the signed-in account? Existing cloud data will require a conflict choice.'**
  String get onlineImportPreview;

  /// No description provided for @onlineNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Set recovery password'**
  String get onlineNewPassword;

  /// No description provided for @onlineAuthenticated.
  ///
  /// In en, this message translates to:
  /// **'Authenticated online account'**
  String get onlineAuthenticated;

  /// No description provided for @onlineOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline cached identity; online requests disabled'**
  String get onlineOffline;

  /// No description provided for @onlineConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Email confirmation required'**
  String get onlineConfirmation;

  /// No description provided for @onlineLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking online identity'**
  String get onlineLoading;

  /// No description provided for @onlineExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired; sign in again'**
  String get onlineExpired;

  /// No description provided for @onlineSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out; local progress is preserved'**
  String get onlineSignedOut;

  /// No description provided for @betaPort.
  ///
  /// In en, this message translates to:
  /// **'Beta harbor'**
  String get betaPort;

  /// No description provided for @betaDifficulty.
  ///
  /// In en, this message translates to:
  /// **'Development difficulty'**
  String get betaDifficulty;

  /// No description provided for @tutorialSendCargo.
  ///
  /// In en, this message translates to:
  /// **'Send accessible cargo to a matching ship.'**
  String get tutorialSendCargo;

  /// No description provided for @tutorialMultipleShips.
  ///
  /// In en, this message translates to:
  /// **'Compare eligible ships before choosing a destination.'**
  String get tutorialMultipleShips;

  /// No description provided for @tutorialCargoSizes.
  ///
  /// In en, this message translates to:
  /// **'Check cargo capacity units and ship capacity.'**
  String get tutorialCargoSizes;

  /// No description provided for @tutorialBlockers.
  ///
  /// In en, this message translates to:
  /// **'Remove the physical cargo blocking access.'**
  String get tutorialBlockers;

  /// No description provided for @tutorialMultipleBlockers.
  ///
  /// In en, this message translates to:
  /// **'Clear every physical blocker before lifting the cargo below.'**
  String get tutorialMultipleBlockers;

  /// No description provided for @tutorialStorage.
  ///
  /// In en, this message translates to:
  /// **'Use the temporary depot to expose cargo; retrieve it when the matching ship arrives.'**
  String get tutorialStorage;

  /// No description provided for @tutorialFifo.
  ///
  /// In en, this message translates to:
  /// **'Completing a ship brings the next queued ship into the harbor.'**
  String get tutorialFifo;

  /// No description provided for @tutorialFuture.
  ///
  /// In en, this message translates to:
  /// **'Schedule delayed cargo and wait for its reserved delivery to complete.'**
  String get tutorialFuture;

  /// No description provided for @tutorialConsequence.
  ///
  /// In en, this message translates to:
  /// **'Move cargo through a transfer point to reach the shared ships.'**
  String get tutorialConsequence;

  /// No description provided for @tutorialLinked.
  ///
  /// In en, this message translates to:
  /// **'Send every accessible member of the linked group atomically.'**
  String get tutorialLinked;

  /// No description provided for @tutorialBalance.
  ///
  /// In en, this message translates to:
  /// **'Respect the ship\'s weight and regional balance conditions.'**
  String get tutorialBalance;

  /// No description provided for @tutorialTransformation.
  ///
  /// In en, this message translates to:
  /// **'Use an allowed recipe within the transformation rights budget.'**
  String get tutorialTransformation;

  /// No description provided for @tutorialCombined.
  ///
  /// In en, this message translates to:
  /// **'Coordinate linked groups with delayed delivery reservations.'**
  String get tutorialCombined;

  /// No description provided for @betaLevel.
  ///
  /// In en, this message translates to:
  /// **'Beta level'**
  String get betaLevel;

  /// No description provided for @dailyMissions.
  ///
  /// In en, this message translates to:
  /// **'Daily missions'**
  String get dailyMissions;

  /// No description provided for @dailyPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period ends'**
  String get dailyPeriod;

  /// No description provided for @dailySettlementNotice.
  ///
  /// In en, this message translates to:
  /// **'Progress is recorded when a Journey or Endless run ends. Days use UTC.'**
  String get dailySettlementNotice;

  /// No description provided for @dailyCredits.
  ///
  /// In en, this message translates to:
  /// **'credits'**
  String get dailyCredits;

  /// No description provided for @dailyClaimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get dailyClaimed;

  /// No description provided for @dailyClaim.
  ///
  /// In en, this message translates to:
  /// **'Claim reward'**
  String get dailyClaim;

  /// No description provided for @dailyComplete.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get dailyComplete;

  /// No description provided for @dailyProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get dailyProgress;

  /// No description provided for @dailyStreak.
  ///
  /// In en, this message translates to:
  /// **'Login streak'**
  String get dailyStreak;

  /// No description provided for @dailyJourney.
  ///
  /// In en, this message translates to:
  /// **'Complete Journey levels'**
  String get dailyJourney;

  /// No description provided for @dailyStars.
  ///
  /// In en, this message translates to:
  /// **'Earn new stars'**
  String get dailyStars;

  /// No description provided for @dailyUnassisted.
  ///
  /// In en, this message translates to:
  /// **'Win without assistance'**
  String get dailyUnassisted;

  /// No description provided for @dailyShips.
  ///
  /// In en, this message translates to:
  /// **'Dispatch ships'**
  String get dailyShips;

  /// No description provided for @dailyCargo.
  ///
  /// In en, this message translates to:
  /// **'Complete cargo obligations'**
  String get dailyCargo;

  /// No description provided for @dailyWaves.
  ///
  /// In en, this message translates to:
  /// **'Complete Endless waves in one run'**
  String get dailyWaves;

  /// No description provided for @dailyScore.
  ///
  /// In en, this message translates to:
  /// **'Reach an Endless score'**
  String get dailyScore;

  /// No description provided for @dailyFuture.
  ///
  /// In en, this message translates to:
  /// **'Complete Future Move'**
  String get dailyFuture;

  /// No description provided for @dailyLinked.
  ///
  /// In en, this message translates to:
  /// **'Dispatch Linked Cargo'**
  String get dailyLinked;

  /// No description provided for @dailyConsequence.
  ///
  /// In en, this message translates to:
  /// **'Complete an area transfer'**
  String get dailyConsequence;

  /// No description provided for @dailyBalance.
  ///
  /// In en, this message translates to:
  /// **'Complete a balanced ship'**
  String get dailyBalance;

  /// No description provided for @dailyTransformation.
  ///
  /// In en, this message translates to:
  /// **'Transform cargo'**
  String get dailyTransformation;

  /// No description provided for @securityReauth.
  ///
  /// In en, this message translates to:
  /// **'Sign in again before requesting account closure.'**
  String get securityReauth;

  /// No description provided for @securityClosureHeld.
  ///
  /// In en, this message translates to:
  /// **'Cloud data and public profile were cleared. Your financial value and records are retained; deletion awaits review.'**
  String get securityClosureHeld;

  /// No description provided for @securityClosurePending.
  ///
  /// In en, this message translates to:
  /// **'Resolve the pending account operation in the store before requesting closure.'**
  String get securityClosurePending;

  /// No description provided for @introWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome aboard, Captain!'**
  String get introWelcomeTitle;

  /// No description provided for @introWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Get cargo from the quay to the ships. Try the controls here before your first voyage.'**
  String get introWelcomeBody;

  /// No description provided for @introLoadTitle.
  ///
  /// In en, this message translates to:
  /// **'Load and set sail'**
  String get introLoadTitle;

  /// No description provided for @introLoadBody.
  ///
  /// In en, this message translates to:
  /// **'Match the mark on the cargo to the ship’s flag. A single eligible ship loads automatically. Full, balanced ships set sail.'**
  String get introLoadBody;

  /// No description provided for @introPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan every move'**
  String get introPlanTitle;

  /// No description provided for @introPlanBody.
  ///
  /// In en, this message translates to:
  /// **'Pick an icon to practise transfers, balance or linked loads. Practice does not affect your save.'**
  String get introPlanBody;

  /// No description provided for @introWorldTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore the world'**
  String get introWorldTitle;

  /// No description provided for @introWorldBody.
  ///
  /// In en, this message translates to:
  /// **'Solve new puzzles across different ports and continue your journey.'**
  String get introWorldBody;

  /// No description provided for @introModesTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your course'**
  String get introModesTitle;

  /// No description provided for @introModesBody.
  ///
  /// In en, this message translates to:
  /// **'Travel the world in Journey or challenge yourself in Endless.'**
  String get introModesBody;

  /// No description provided for @introNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// No description provided for @introStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get introStart;

  /// No description provided for @gameIntroduction.
  ///
  /// In en, this message translates to:
  /// **'Game introduction'**
  String get gameIntroduction;

  /// No description provided for @introSail.
  ///
  /// In en, this message translates to:
  /// **'Set sail!'**
  String get introSail;

  /// No description provided for @introAdventure.
  ///
  /// In en, this message translates to:
  /// **'Start your adventure!'**
  String get introAdventure;

  /// No description provided for @introTapShip.
  ///
  /// In en, this message translates to:
  /// **'Tap the ship to make a splash.'**
  String get introTapShip;

  /// No description provided for @introDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get introDemo;

  /// No description provided for @introSelectPort.
  ///
  /// In en, this message translates to:
  /// **'Pick a port marker to trace the route.'**
  String get introSelectPort;

  /// No description provided for @introPickCargo.
  ///
  /// In en, this message translates to:
  /// **'Tap the blue diamond. Follow its flag.'**
  String get introPickCargo;

  /// No description provided for @introWrongCargo.
  ///
  /// In en, this message translates to:
  /// **'Try the blue diamond first in this drill.'**
  String get introWrongCargo;

  /// No description provided for @introCargoLoaded.
  ///
  /// In en, this message translates to:
  /// **'Both ships have set sail!'**
  String get introCargoLoaded;

  /// No description provided for @introPracticeDelivered.
  ///
  /// In en, this message translates to:
  /// **'Cargo delivered to the ship!'**
  String get introPracticeDelivered;

  /// No description provided for @introTopFirst.
  ///
  /// In en, this message translates to:
  /// **'Tap the yellow load to store it.'**
  String get introTopFirst;

  /// No description provided for @introBlockedCargo.
  ///
  /// In en, this message translates to:
  /// **'This load is blocked. Move the top cargo first.'**
  String get introBlockedCargo;

  /// No description provided for @introPathClear.
  ///
  /// In en, this message translates to:
  /// **'Path clear! Tap the blue load to ship it.'**
  String get introPathClear;

  /// No description provided for @introDepot.
  ///
  /// In en, this message translates to:
  /// **'Depot'**
  String get introDepot;

  /// No description provided for @introSelectMode.
  ///
  /// In en, this message translates to:
  /// **'Tap a card to explore your course.'**
  String get introSelectMode;

  /// No description provided for @introJourneyDemo.
  ///
  /// In en, this message translates to:
  /// **'Journey · Solve puzzles as you travel between ports.'**
  String get introJourneyDemo;

  /// No description provided for @introEndlessDemo.
  ///
  /// In en, this message translates to:
  /// **'Endless · Keep the cargo flowing and challenge yourself.'**
  String get introEndlessDemo;

  /// No description provided for @introGold.
  ///
  /// In en, this message translates to:
  /// **'Now send the yellow star.'**
  String get introGold;

  /// No description provided for @introStored.
  ///
  /// In en, this message translates to:
  /// **'Blue shipped. Yellow is waiting in storage.'**
  String get introStored;

  /// No description provided for @introAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get introAgain;

  /// No description provided for @introLift.
  ///
  /// In en, this message translates to:
  /// **'Loading the ship…'**
  String get introLift;

  /// No description provided for @introStack.
  ///
  /// In en, this message translates to:
  /// **'Stacks'**
  String get introStack;

  /// No description provided for @introTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get introTransfer;

  /// No description provided for @introBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get introBalance;

  /// No description provided for @introConvert.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get introConvert;

  /// No description provided for @introDelay.
  ///
  /// In en, this message translates to:
  /// **'Wait'**
  String get introDelay;

  /// No description provided for @introPracticeA.
  ///
  /// In en, this message translates to:
  /// **'Select the blue cargo in area A.'**
  String get introPracticeA;

  /// No description provided for @introPracticeB.
  ///
  /// In en, this message translates to:
  /// **'Tap the green arrow to move it to the transfer point.'**
  String get introPracticeB;

  /// No description provided for @introPracticeC.
  ///
  /// In en, this message translates to:
  /// **'Switch to area B to collect the load.'**
  String get introPracticeC;

  /// No description provided for @introPracticeD.
  ///
  /// In en, this message translates to:
  /// **'The cargo is now available in B.'**
  String get introPracticeD;

  /// No description provided for @introEven.
  ///
  /// In en, this message translates to:
  /// **'One unit is front left. Where should the next go?'**
  String get introEven;

  /// No description provided for @introLeftHeavy.
  ///
  /// In en, this message translates to:
  /// **'Too much on the left. Try the right side.'**
  String get introLeftHeavy;

  /// No description provided for @introBowHeavy.
  ///
  /// In en, this message translates to:
  /// **'The bow is heavy. Try the stern.'**
  String get introBowHeavy;

  /// No description provided for @introBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced! Both sides and both ends are even.'**
  String get introBalanced;

  /// No description provided for @introPair.
  ///
  /// In en, this message translates to:
  /// **'Select both purple raw loads.'**
  String get introPair;

  /// No description provided for @introPairReady.
  ///
  /// In en, this message translates to:
  /// **'Tap Merge to make one long load.'**
  String get introPairReady;

  /// No description provided for @introConverted.
  ///
  /// In en, this message translates to:
  /// **'Two small raw loads made one long red load.'**
  String get introConverted;

  /// No description provided for @introReserve.
  ///
  /// In en, this message translates to:
  /// **'Select the hourglass load. Delivery takes one turn.'**
  String get introReserve;

  /// No description provided for @introWaitOne.
  ///
  /// In en, this message translates to:
  /// **'Delivery queued. Tap Wait to advance one turn.'**
  String get introWaitOne;

  /// No description provided for @introDelivered.
  ///
  /// In en, this message translates to:
  /// **'One turn later, the load is on board.'**
  String get introDelivered;

  /// No description provided for @introLab.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get introLab;

  /// No description provided for @introSlotFL.
  ///
  /// In en, this message translates to:
  /// **'Front left'**
  String get introSlotFL;

  /// No description provided for @introSlotFR.
  ///
  /// In en, this message translates to:
  /// **'Front right'**
  String get introSlotFR;

  /// No description provided for @introSlotRL.
  ///
  /// In en, this message translates to:
  /// **'Rear left'**
  String get introSlotRL;

  /// No description provided for @introSlotRR.
  ///
  /// In en, this message translates to:
  /// **'Rear right'**
  String get introSlotRR;

  /// No description provided for @introLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked cargo'**
  String get introLinked;

  /// No description provided for @introLinkedPick.
  ///
  /// In en, this message translates to:
  /// **'Tap either of the linked containers.'**
  String get introLinkedPick;

  /// No description provided for @introLinkedShip.
  ///
  /// In en, this message translates to:
  /// **'Both selected. Tap the ship with two free spaces.'**
  String get introLinkedShip;

  /// No description provided for @introLinkedDone.
  ///
  /// In en, this message translates to:
  /// **'Both shipped together. They cannot be taken back separately.'**
  String get introLinkedDone;

  /// No description provided for @introPracticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Quay practice'**
  String get introPracticeTitle;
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
