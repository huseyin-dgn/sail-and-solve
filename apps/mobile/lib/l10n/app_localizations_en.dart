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
  String get storeTitle => 'Store · development';

  @override
  String get storeDeletionNotice =>
      'Accounts with financial intents or receipts require a retention/refund review before deletion. Pending rights are preserved; automated financial account closure is unavailable.';

  @override
  String get storeHint => 'Existing Endless hint';

  @override
  String storeHintSuggestion(String cargo, String target) {
    return 'Hint: $cargo → $target';
  }

  @override
  String get storeHintPrepared =>
      'The existing engine prepared a legal hint for this board.';

  @override
  String get storeCreditPack =>
      'Development credit pack · native store unavailable';

  @override
  String get storeRewarded => 'Optional rewarded ad · unavailable';

  @override
  String get storeOtherHelp => 'Other helpers · unsupported';

  @override
  String get storePersonal => 'Personal offline credits';

  @override
  String get storeVerified => 'Server development credits';

  @override
  String get storeTrust =>
      'Same currency, separate sources. Personal saves cannot create server credits. Neither balance is usable in ranked play.';

  @override
  String get storeLinkRequirement =>
      'Before using a server hint, explicitly link or restore this account\'s personal profile and save a cloud backup. This does not credit the server balance. Open a normal run afterward.';

  @override
  String storeOfflineHint(int price, int limit) {
    return 'Personal hint · $price credits · up to $limit per run';
  }

  @override
  String get storeOpenRun => 'Open normal Endless to use an existing hint';

  @override
  String storeBuy(int price) {
    return 'Buy server hint entitlement · $price credits';
  }

  @override
  String get storeConfirm =>
      'Confirm this development purchase? Free hints remain available. Server credits do not change the personal wallet.';

  @override
  String get storeUse => 'Use entitlement in this personal run';

  @override
  String get storeRecover => 'Recover pending hint · restore prepared run';

  @override
  String get storeRecoveryNotice =>
      'Restore the exact prepared personal run after server authorization? The previous local copy is backed up. No new entitlement is issued.';

  @override
  String get storeRefresh => 'Refresh server history';

  @override
  String get storeRetry => 'Retry the same purchase';

  @override
  String get storeHistory => 'Server transactions and entitlements';

  @override
  String get storeAvailable => 'Available';

  @override
  String get storeConsumed => 'Used';

  @override
  String get storeReversed => 'Reversed';

  @override
  String get storeCreditEntry => 'Development server credit';

  @override
  String get storeDebitEntry => 'Hint purchase';

  @override
  String get storeUnavailable =>
      'Online store unavailable. Normal offline play continues.';

  @override
  String get storePending =>
      'Pending or retry required. No success until durable confirmation.';

  @override
  String get storeCommitted => 'Committed. Receipt saved by the server.';

  @override
  String get storeInsufficient =>
      'Insufficient server credits. Your personal balance is unchanged.';

  @override
  String get storeProviderNotice =>
      'Real payments and ad requests are disabled. Provider accounts, verification, consent, capacity and platform tests are required before release.';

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
  String get artNotice => 'Harbor illustration';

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
  String get gameUnavailable => 'Choose Journey or Endless to start playing.';

  @override
  String get comingSoon => 'PLAY';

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
      'Development audio. Playback begins after your first interaction; vibration depends on your device.';

  @override
  String get masterMute => 'Mute all audio';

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
      'Keep the harbor moving with renewing cargo and ships. Save your run and continue later.';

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
      'Development version. Gameplay is available with development levels; production content is still being prepared.';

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

  @override
  String get progressLevel => 'Player level';

  @override
  String get progressXp => 'Total XP';

  @override
  String get progressCurrency => 'Game currency';

  @override
  String get progressAchievements => 'Achievements';

  @override
  String get progressRewards => 'Rewards';

  @override
  String get progressRecords => 'Personal records and recent runs';

  @override
  String get progressScore => 'Score';

  @override
  String get progressNewRecord => 'New personal record';

  @override
  String get progressPreviousRecord => 'Previous record';

  @override
  String get progressClaim => 'Claim reward';

  @override
  String get progressClaimed => 'Claimed';

  @override
  String get progressHidden => 'Hidden achievement';

  @override
  String get progressDevelopment => 'Development policy; values are not final.';

  @override
  String get progressSaveError => 'Progress could not be saved. Retry.';

  @override
  String get progressPurchaseError =>
      'Purchase unavailable or insufficient balance. Nothing was charged.';

  @override
  String get progressPurchaseSuccess => 'Hint purchased and saved.';

  @override
  String progressBuyHint(int price) {
    return 'Development hint: $price currency';
  }

  @override
  String progressRewardTotals(int xp, int currency) {
    return '+$xp XP / +$currency currency';
  }

  @override
  String progressNext(int xp) {
    return '$xp XP to the next level';
  }

  @override
  String get progressMaximum => 'Maximum configured level reached';

  @override
  String progressConfirmPurchase(int price) {
    return 'Spend $price currency for a legal hint? Free hint rights remain available.';
  }

  @override
  String progressAchievementName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'achievement_first': 'First voyage',
      'achievement_three': 'Three stars',
      'achievement_port': 'Harbor complete',
      'achievement_cargo': 'Cargo obligations',
      'achievement_ships': 'Ships departed',
      'achievement_waves': 'Endless waves',
      'achievement_future': 'Future Move completed',
      'achievement_consequence': 'Area transfer',
      'achievement_linked': 'Linked Cargo transfer',
      'achievement_balance': 'Balanced ship completed',
      'achievement_transformation': 'Cargo transformed',
      'achievement_unassisted': 'Unassisted victory',
      'achievement_level': 'Player level milestone',
      'other': 'Achievement',
    });
    return '$_temp0';
  }

  @override
  String progressAchievementDescription(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'achievement_first_description': 'Complete your first Journey level.',
      'achievement_three_description': 'Earn three real stars in a level.',
      'achievement_port_description':
          'Complete all required verified levels in a harbor.',
      'achievement_cargo_description':
          'Complete cargo obligations; transformed roots count once.',
      'achievement_ships_description': 'Dispatch ships in completed results.',
      'achievement_waves_description':
          'Reach the target waves in one Endless run.',
      'achievement_future_description':
          'Complete a Future Move; scheduling alone does not count.',
      'achievement_consequence_description':
          'Complete a valid transfer between areas.',
      'achievement_linked_description':
          'Complete an atomic Linked Cargo transfer.',
      'achievement_balance_description':
          'Dispatch a ship satisfying its balance rules.',
      'achievement_transformation_description':
          'Complete a valid cargo transformation.',
      'achievement_unassisted_description':
          'Win without help, Undo or checkpoint restore.',
      'achievement_level_description':
          'Reach the configured player level milestone.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get betaContent => 'Beta content';

  @override
  String get onlineAccount => 'Online account';

  @override
  String get onlineDelete => 'Delete online account';

  @override
  String get onlineDeleteNotice =>
      'Request closure, clear cloud data and public profile, and stop online transactions? Financial records and rights are retained; deletion may await review. Local gameplay data stays on this device.';

  @override
  String get rankedTitle => 'Verified Endless beta';

  @override
  String get rankedNotice =>
      'Optional finite 12-cargo ranked run. No assistance, time scoring, XP or credit rewards. Personal offline records and private cloud backups are separate from verified scores.';

  @override
  String get rankedRequiresAccount =>
      'A confirmed permanent online account and configured replay server are required. Normal Endless remains playable offline.';

  @override
  String get rankedStart => 'Start server-issued ranked run';

  @override
  String get rankedRetry => 'Retry pending ranked submission';

  @override
  String get rankedDiscard => 'Leave ranked run';

  @override
  String get rankedRefresh => 'Refresh verified leaderboard';

  @override
  String get rankedOwn => 'Verified best score';

  @override
  String get rankedGoal => 'Ranked cargo goal';

  @override
  String get rankedSubmit => 'Submit for server verification';

  @override
  String get rankedVerified => 'Server verified';

  @override
  String get rankedRejected => 'Server rejected this replay';

  @override
  String get rankedPending =>
      'Verification pending; retry within the server expiry window';

  @override
  String get cloudSave => 'Private cloud backup';

  @override
  String get cloudLastSync => 'Last successful sync (UTC)';

  @override
  String get cloudLocal => 'Local copy';

  @override
  String get cloudRemote => 'Cloud copy';

  @override
  String get cloudSync => 'Sync now';

  @override
  String get cloudChooseLocal => 'Use this local copy';

  @override
  String get cloudRestore => 'Restore cloud copy';

  @override
  String get cloudConflictNotice =>
      'Keep the selected copy without merging credits or receipts. A local recovery backup is retained. Restoring replaces this profile\'s progress and invalidates any active game session. Continue?';

  @override
  String get cloudSynced => 'Cloud backup saved';

  @override
  String get cloudSyncing => 'Saving cloud backup';

  @override
  String get cloudConflict => 'Two copies differ. Choose which one to keep.';

  @override
  String get cloudPending => 'Local changes pending';

  @override
  String get cloudOversized =>
      'Backup exceeds the 2 MiB limit; local play is preserved.';

  @override
  String get cloudQuota =>
      'Exact operation history is full. Local play remains available; archival requires a future safe migration.';

  @override
  String get cloudRetry =>
      'Service busy or unavailable; bounded retry is scheduled.';

  @override
  String get cloudReady =>
      'Local play is available. Import this profile or restore your existing private backup.';

  @override
  String get onlineUnavailable =>
      'Online services are not configured. Local play remains available.';

  @override
  String get onlineCheckAccount =>
      'Check your account status and, when required, confirm your email using the link sent to you.';

  @override
  String get onlinePrivateNotice =>
      'Cloud saves are private personal backups. Offline XP, credits and scores are not verified online rewards or leaderboard proof.';

  @override
  String get onlineAnonymousWarning =>
      'An anonymous online account cannot be recovered if this device and session are lost. Link an email to keep access.';

  @override
  String get onlineAnonymous => 'Create anonymous online session';

  @override
  String get onlineRefresh => 'Refresh online status';

  @override
  String get onlineLink => 'Link email to anonymous account';

  @override
  String get onlineImport => 'Bind and import this local profile';

  @override
  String get onlineImportPreview =>
      'Keep a local recovery backup and bind this profile to the signed-in account? Existing cloud data will require a conflict choice.';

  @override
  String get onlineNewPassword => 'Set recovery password';

  @override
  String get onlineAuthenticated => 'Authenticated online account';

  @override
  String get onlineOffline =>
      'Offline cached identity; online requests disabled';

  @override
  String get onlineConfirmation => 'Email confirmation required';

  @override
  String get onlineLoading => 'Checking online identity';

  @override
  String get onlineExpired => 'Session expired; sign in again';

  @override
  String get onlineSignedOut => 'Signed out; local progress is preserved';

  @override
  String get betaPort => 'Beta harbor';

  @override
  String get betaDifficulty => 'Development difficulty';

  @override
  String get tutorialSendCargo => 'Send accessible cargo to a matching ship.';

  @override
  String get tutorialMultipleShips =>
      'Compare eligible ships before choosing a destination.';

  @override
  String get tutorialCargoSizes =>
      'Check cargo capacity units and ship capacity.';

  @override
  String get tutorialBlockers => 'Remove the physical cargo blocking access.';

  @override
  String get tutorialMultipleBlockers =>
      'Clear every physical blocker before lifting the cargo below.';

  @override
  String get tutorialStorage =>
      'Use the temporary depot to expose cargo; retrieve it when the matching ship arrives.';

  @override
  String get tutorialFifo =>
      'Completing a ship brings the next queued ship into the harbor.';

  @override
  String get tutorialFuture =>
      'Schedule delayed cargo and wait for its reserved delivery to complete.';

  @override
  String get tutorialConsequence =>
      'Move cargo through a transfer point to reach the shared ships.';

  @override
  String get tutorialLinked =>
      'Send every accessible member of the linked group atomically.';

  @override
  String get tutorialBalance =>
      'Respect the ship\'s weight and regional balance conditions.';

  @override
  String get tutorialTransformation =>
      'Use an allowed recipe within the transformation rights budget.';

  @override
  String get tutorialCombined =>
      'Coordinate linked groups with delayed delivery reservations.';

  @override
  String get betaLevel => 'Beta level';

  @override
  String get dailyMissions => 'Daily missions';

  @override
  String get dailyPeriod => 'Period ends';

  @override
  String get dailySettlementNotice =>
      'Progress is recorded when a Journey or Endless run ends. Days use UTC.';

  @override
  String get dailyCredits => 'credits';

  @override
  String get dailyClaimed => 'Claimed';

  @override
  String get dailyClaim => 'Claim reward';

  @override
  String get dailyComplete => 'Completed';

  @override
  String get dailyProgress => 'In progress';

  @override
  String get dailyStreak => 'Login streak';

  @override
  String get dailyJourney => 'Complete Journey levels';

  @override
  String get dailyStars => 'Earn new stars';

  @override
  String get dailyUnassisted => 'Win without assistance';

  @override
  String get dailyShips => 'Dispatch ships';

  @override
  String get dailyCargo => 'Complete cargo obligations';

  @override
  String get dailyWaves => 'Complete Endless waves in one run';

  @override
  String get dailyScore => 'Reach an Endless score';

  @override
  String get dailyFuture => 'Complete Future Move';

  @override
  String get dailyLinked => 'Dispatch Linked Cargo';

  @override
  String get dailyConsequence => 'Complete an area transfer';

  @override
  String get dailyBalance => 'Complete a balanced ship';

  @override
  String get dailyTransformation => 'Transform cargo';

  @override
  String get securityReauth =>
      'Sign in again before requesting account closure.';

  @override
  String get securityClosureHeld =>
      'Cloud data and public profile were cleared. Your financial value and records are retained; deletion awaits review.';

  @override
  String get securityClosurePending =>
      'Resolve the pending account operation in the store before requesting closure.';

  @override
  String get introWelcomeTitle => 'Welcome aboard, Captain!';

  @override
  String get introWelcomeBody =>
      'Get cargo from the quay to the ships. Try the controls here before your first voyage.';

  @override
  String get introLoadTitle => 'Load and set sail';

  @override
  String get introLoadBody =>
      'Match the mark on the cargo to the ship’s flag. A single eligible ship loads automatically. Full, balanced ships set sail.';

  @override
  String get introPlanTitle => 'Plan every move';

  @override
  String get introPlanBody =>
      'Pick an icon to practise transfers, balance or linked loads. Practice does not affect your save.';

  @override
  String get introWorldTitle => 'Explore the world';

  @override
  String get introWorldBody =>
      'Solve new puzzles across different ports and continue your journey.';

  @override
  String get introModesTitle => 'Choose your course';

  @override
  String get introModesBody =>
      'Travel the world in Journey or challenge yourself in Endless.';

  @override
  String get introNext => 'Next';

  @override
  String get introStart => 'Get started';

  @override
  String get gameIntroduction => 'Game introduction';

  @override
  String get introSail => 'Set sail!';

  @override
  String get introAdventure => 'Start your adventure!';

  @override
  String get introTapShip => 'Tap the ship to make a splash.';

  @override
  String get introDemo => 'Demo';

  @override
  String get introSelectPort => 'Pick a port marker to trace the route.';

  @override
  String get introPickCargo => 'Tap the blue diamond. Follow its flag.';

  @override
  String get introWrongCargo => 'Try the blue diamond first in this drill.';

  @override
  String get introCargoLoaded => 'Both ships have set sail!';

  @override
  String get introPracticeDelivered => 'Cargo delivered to the ship!';

  @override
  String get introTopFirst => 'Tap the yellow load to store it.';

  @override
  String get introBlockedCargo =>
      'This load is blocked. Move the top cargo first.';

  @override
  String get introPathClear => 'Path clear! Tap the blue load to ship it.';

  @override
  String get introDepot => 'Depot';

  @override
  String get introSelectMode => 'Tap a card to explore your course.';

  @override
  String get introJourneyDemo =>
      'Journey · Solve puzzles as you travel between ports.';

  @override
  String get introEndlessDemo =>
      'Endless · Keep the cargo flowing and challenge yourself.';

  @override
  String get introGold => 'Now send the yellow star.';

  @override
  String get introStored => 'Blue shipped. Yellow is waiting in storage.';

  @override
  String get introAgain => 'Try again';

  @override
  String get introLift => 'Loading the ship…';

  @override
  String get introStack => 'Stacks';

  @override
  String get introTransfer => 'Transfer';

  @override
  String get introBalance => 'Balance';

  @override
  String get introConvert => 'Merge';

  @override
  String get introDelay => 'Wait';

  @override
  String get introPracticeA => 'Select the blue cargo in area A.';

  @override
  String get introPracticeB =>
      'Tap the green arrow to move it to the transfer point.';

  @override
  String get introPracticeC => 'Switch to area B to collect the load.';

  @override
  String get introPracticeD => 'The cargo is now available in B.';

  @override
  String get introEven => 'One unit is front left. Where should the next go?';

  @override
  String get introLeftHeavy => 'Too much on the left. Try the right side.';

  @override
  String get introBowHeavy => 'The bow is heavy. Try the stern.';

  @override
  String get introBalanced => 'Balanced! Both sides and both ends are even.';

  @override
  String get introPair => 'Select both purple raw loads.';

  @override
  String get introPairReady => 'Tap Merge to make one long load.';

  @override
  String get introConverted => 'Two small raw loads made one long red load.';

  @override
  String get introReserve =>
      'Select the hourglass load. Delivery takes one turn.';

  @override
  String get introWaitOne => 'Delivery queued. Tap Wait to advance one turn.';

  @override
  String get introDelivered => 'One turn later, the load is on board.';

  @override
  String get introLab => 'Practice';

  @override
  String get introSlotFL => 'Front left';

  @override
  String get introSlotFR => 'Front right';

  @override
  String get introSlotRL => 'Rear left';

  @override
  String get introSlotRR => 'Rear right';

  @override
  String get introLinked => 'Linked cargo';

  @override
  String get introLinkedPick => 'Tap either of the linked containers.';

  @override
  String get introLinkedShip =>
      'Both selected. Tap the ship with two free spaces.';

  @override
  String get introLinkedDone =>
      'Both shipped together. They cannot be taken back separately.';

  @override
  String get introPracticeTitle => 'Quay practice';
}
