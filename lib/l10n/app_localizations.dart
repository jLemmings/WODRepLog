import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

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
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'WODRepLog'**
  String get appTitle;

  /// No description provided for @tabWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get tabWorkout;

  /// No description provided for @tabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tabHistory;

  /// No description provided for @tabStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get tabStats;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @notesHint.
  ///
  /// In en, this message translates to:
  /// **'How did it feel? Scaling, weights used…'**
  String get notesHint;

  /// No description provided for @chooseFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s the workout today?'**
  String get chooseFormatTitle;

  /// No description provided for @chooseFormatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a format. Adjust it on the next screen.'**
  String get chooseFormatSubtitle;

  /// No description provided for @amrapTitle.
  ///
  /// In en, this message translates to:
  /// **'AMRAP'**
  String get amrapTitle;

  /// No description provided for @amrapDescription.
  ///
  /// In en, this message translates to:
  /// **'As many rounds as possible'**
  String get amrapDescription;

  /// No description provided for @emomTitle.
  ///
  /// In en, this message translates to:
  /// **'EMOM'**
  String get emomTitle;

  /// No description provided for @emomDescription.
  ///
  /// In en, this message translates to:
  /// **'Every minute on the minute'**
  String get emomDescription;

  /// No description provided for @forTimeTitle.
  ///
  /// In en, this message translates to:
  /// **'For Time'**
  String get forTimeTitle;

  /// No description provided for @forTimeDescription.
  ///
  /// In en, this message translates to:
  /// **'Race the clock, tap finish'**
  String get forTimeDescription;

  /// No description provided for @tabataTitle.
  ///
  /// In en, this message translates to:
  /// **'Tabata'**
  String get tabataTitle;

  /// No description provided for @tabataDescription.
  ///
  /// In en, this message translates to:
  /// **'Work and rest intervals'**
  String get tabataDescription;

  /// No description provided for @benchmarks.
  ///
  /// In en, this message translates to:
  /// **'Benchmarks'**
  String get benchmarks;

  /// No description provided for @myWorkouts.
  ///
  /// In en, this message translates to:
  /// **'My workouts'**
  String get myWorkouts;

  /// No description provided for @deletePresetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the saved workout \"{name}\"?'**
  String deletePresetConfirm(String name);

  /// No description provided for @capLabel.
  ///
  /// In en, this message translates to:
  /// **'{time} cap'**
  String capLabel(String time);

  /// No description provided for @workoutName.
  ///
  /// In en, this message translates to:
  /// **'Workout name'**
  String get workoutName;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @durationHelper.
  ///
  /// In en, this message translates to:
  /// **'Total time on the clock.'**
  String get durationHelper;

  /// No description provided for @timeCap.
  ///
  /// In en, this message translates to:
  /// **'Time cap'**
  String get timeCap;

  /// No description provided for @timeCapHelper.
  ///
  /// In en, this message translates to:
  /// **'The clock stops here if you have not finished.'**
  String get timeCapHelper;

  /// No description provided for @rounds.
  ///
  /// In en, this message translates to:
  /// **'Rounds'**
  String get rounds;

  /// No description provided for @roundsHelper.
  ///
  /// In en, this message translates to:
  /// **'Total work intervals.'**
  String get roundsHelper;

  /// No description provided for @tabataRoundsHelper.
  ///
  /// In en, this message translates to:
  /// **'Number of work and rest cycles.'**
  String get tabataRoundsHelper;

  /// No description provided for @intervalLength.
  ///
  /// In en, this message translates to:
  /// **'Interval length'**
  String get intervalLength;

  /// No description provided for @intervalLengthHelper.
  ///
  /// In en, this message translates to:
  /// **'Minutes and seconds per round.'**
  String get intervalLengthHelper;

  /// No description provided for @workInterval.
  ///
  /// In en, this message translates to:
  /// **'Work interval'**
  String get workInterval;

  /// No description provided for @workIntervalHelper.
  ///
  /// In en, this message translates to:
  /// **'Minutes and seconds of effort.'**
  String get workIntervalHelper;

  /// No description provided for @restInterval.
  ///
  /// In en, this message translates to:
  /// **'Rest interval'**
  String get restInterval;

  /// No description provided for @restIntervalHelper.
  ///
  /// In en, this message translates to:
  /// **'Recovery between rounds.'**
  String get restIntervalHelper;

  /// No description provided for @countdownSeconds.
  ///
  /// In en, this message translates to:
  /// **'Countdown (seconds)'**
  String get countdownSeconds;

  /// No description provided for @countdownCaption.
  ///
  /// In en, this message translates to:
  /// **'Time to get set before the clock starts.'**
  String get countdownCaption;

  /// No description provided for @invalidTimer.
  ///
  /// In en, this message translates to:
  /// **'Set a duration and at least one round.'**
  String get invalidTimer;

  /// No description provided for @startTimer.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get startTimer;

  /// No description provided for @startRecording.
  ///
  /// In en, this message translates to:
  /// **'Open camera'**
  String get startRecording;

  /// No description provided for @saveAsPreset.
  ///
  /// In en, this message translates to:
  /// **'Save workout'**
  String get saveAsPreset;

  /// No description provided for @presetSaved.
  ///
  /// In en, this message translates to:
  /// **'Workout saved'**
  String get presetSaved;

  /// No description provided for @recordProofTitle.
  ///
  /// In en, this message translates to:
  /// **'Record proof video'**
  String get recordProofTitle;

  /// No description provided for @recordProofSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Film the workout with athlete, event and timer burned into the video.'**
  String get recordProofSubtitle;

  /// No description provided for @noCamera.
  ///
  /// In en, this message translates to:
  /// **'No camera available on this device.'**
  String get noCamera;

  /// No description provided for @athleteName.
  ///
  /// In en, this message translates to:
  /// **'Athlete name'**
  String get athleteName;

  /// No description provided for @athleteNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sam Briggs'**
  String get athleteNameHint;

  /// No description provided for @eventName.
  ///
  /// In en, this message translates to:
  /// **'Event name'**
  String get eventName;

  /// No description provided for @eventNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Wodapalooza Qualifier'**
  String get eventNameHint;

  /// No description provided for @getReady.
  ///
  /// In en, this message translates to:
  /// **'Get ready'**
  String get getReady;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @restart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get restart;

  /// No description provided for @endWorkout.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endWorkout;

  /// No description provided for @finishWorkout.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finishWorkout;

  /// No description provided for @removeRound.
  ///
  /// In en, this message translates to:
  /// **'Remove a round'**
  String get removeRound;

  /// No description provided for @roundCounter.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 round} other{{count} rounds}}'**
  String roundCounter(int count);

  /// No description provided for @leaveWorkoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'The workout is still running. Leave and discard it?'**
  String get leaveWorkoutConfirm;

  /// No description provided for @work.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get work;

  /// No description provided for @rest.
  ///
  /// In en, this message translates to:
  /// **'Rest'**
  String get rest;

  /// No description provided for @round.
  ///
  /// In en, this message translates to:
  /// **'Round'**
  String get round;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @elapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed'**
  String get elapsed;

  /// No description provided for @elapsedLowercase.
  ///
  /// In en, this message translates to:
  /// **'elapsed'**
  String get elapsedLowercase;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @remainingLowercase.
  ///
  /// In en, this message translates to:
  /// **'remaining'**
  String get remainingLowercase;

  /// No description provided for @nextStartLabel.
  ///
  /// In en, this message translates to:
  /// **'Next start'**
  String get nextStartLabel;

  /// No description provided for @countdown.
  ///
  /// In en, this message translates to:
  /// **'Countdown'**
  String get countdown;

  /// No description provided for @startsIn.
  ///
  /// In en, this message translates to:
  /// **'Starts in'**
  String get startsIn;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @finalTime.
  ///
  /// In en, this message translates to:
  /// **'Final time'**
  String get finalTime;

  /// No description provided for @athlete.
  ///
  /// In en, this message translates to:
  /// **'Athlete'**
  String get athlete;

  /// No description provided for @event.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get event;

  /// No description provided for @workout.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get workout;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @rec.
  ///
  /// In en, this message translates to:
  /// **'REC'**
  String get rec;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'SAVING'**
  String get saving;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @failedInitializeCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera could not be started.'**
  String get failedInitializeCamera;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @errorDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get errorDetails;

  /// No description provided for @errorStartingRecording.
  ///
  /// In en, this message translates to:
  /// **'Error starting video recording: {error}'**
  String errorStartingRecording(String error);

  /// No description provided for @errorStoppingRecording.
  ///
  /// In en, this message translates to:
  /// **'Error stopping video recording: {error}'**
  String errorStoppingRecording(String error);

  /// No description provided for @videoSaved.
  ///
  /// In en, this message translates to:
  /// **'Video with overlay saved to the gallery'**
  String get videoSaved;

  /// No description provided for @videoSavedPlain.
  ///
  /// In en, this message translates to:
  /// **'Video saved to the gallery'**
  String get videoSavedPlain;

  /// No description provided for @videoSavedWithoutOverlay.
  ///
  /// In en, this message translates to:
  /// **'The overlay could not be added. The original video was saved to the gallery.'**
  String get videoSavedWithoutOverlay;

  /// No description provided for @videoKeptLocally.
  ///
  /// In en, this message translates to:
  /// **'Could not save to the gallery. The video is kept at {path}'**
  String videoKeptLocally(String path);

  /// No description provided for @saveResult.
  ///
  /// In en, this message translates to:
  /// **'Save result'**
  String get saveResult;

  /// No description provided for @editResult.
  ///
  /// In en, this message translates to:
  /// **'Edit result'**
  String get editResult;

  /// No description provided for @resultSaved.
  ///
  /// In en, this message translates to:
  /// **'Result saved'**
  String get resultSaved;

  /// No description provided for @cappedQuestion.
  ///
  /// In en, this message translates to:
  /// **'Hit the time cap'**
  String get cappedQuestion;

  /// No description provided for @capped.
  ///
  /// In en, this message translates to:
  /// **'Capped'**
  String get capped;

  /// No description provided for @finishTime.
  ///
  /// In en, this message translates to:
  /// **'Finish time (mm:ss)'**
  String get finishTime;

  /// No description provided for @invalidTime.
  ///
  /// In en, this message translates to:
  /// **'Enter a time like 07:32'**
  String get invalidTime;

  /// No description provided for @extraReps.
  ///
  /// In en, this message translates to:
  /// **'Extra reps'**
  String get extraReps;

  /// No description provided for @roundsAndReps.
  ///
  /// In en, this message translates to:
  /// **'{rounds} rounds + {reps} reps'**
  String roundsAndReps(int rounds, int reps);

  /// No description provided for @completedIn.
  ///
  /// In en, this message translates to:
  /// **'Completed in {time}'**
  String completedIn(String time);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap a workout to edit it. Swipe left to delete.'**
  String get historySubtitle;

  /// No description provided for @noWorkoutsYet.
  ///
  /// In en, this message translates to:
  /// **'No workouts logged yet. Finish a timer to save your first result.'**
  String get noWorkoutsYet;

  /// No description provided for @deleteResultConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this result for \"{name}\"?'**
  String deleteResultConfirm(String name);

  /// No description provided for @bestScore.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get bestScore;

  /// No description provided for @videoRecorded.
  ///
  /// In en, this message translates to:
  /// **'Video recorded'**
  String get videoRecorded;

  /// No description provided for @liftProgress.
  ///
  /// In en, this message translates to:
  /// **'Lift progress'**
  String get liftProgress;

  /// No description provided for @addLift.
  ///
  /// In en, this message translates to:
  /// **'Add lift'**
  String get addLift;

  /// No description provided for @editLift.
  ///
  /// In en, this message translates to:
  /// **'Edit lift'**
  String get editLift;

  /// No description provided for @saveLift.
  ///
  /// In en, this message translates to:
  /// **'Save lift'**
  String get saveLift;

  /// No description provided for @chooseLift.
  ///
  /// In en, this message translates to:
  /// **'Choose a lift'**
  String get chooseLift;

  /// No description provided for @weightIn.
  ///
  /// In en, this message translates to:
  /// **'Weight ({unit})'**
  String weightIn(String unit);

  /// No description provided for @reps.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get reps;

  /// No description provided for @enterWeight.
  ///
  /// In en, this message translates to:
  /// **'Enter a weight'**
  String get enterWeight;

  /// No description provided for @enterReps.
  ///
  /// In en, this message translates to:
  /// **'Enter reps'**
  String get enterReps;

  /// No description provided for @deleteLiftConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this lift entry?'**
  String get deleteLiftConfirm;

  /// No description provided for @noLiftsYet.
  ///
  /// In en, this message translates to:
  /// **'No lifts recorded yet'**
  String get noLiftsYet;

  /// No description provided for @searchLifts.
  ///
  /// In en, this message translates to:
  /// **'Search lifts'**
  String get searchLifts;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @noMatchingLifts.
  ///
  /// In en, this message translates to:
  /// **'No matching lifts'**
  String get noMatchingLifts;

  /// No description provided for @rangeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get rangeAll;

  /// No description provided for @rangeYear.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get rangeYear;

  /// No description provided for @rangeSixMonths.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get rangeSixMonths;

  /// No description provided for @rangeThreeMonths.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get rangeThreeMonths;

  /// No description provided for @currentPr.
  ///
  /// In en, this message translates to:
  /// **'Current PR'**
  String get currentPr;

  /// No description provided for @weightTimesReps.
  ///
  /// In en, this message translates to:
  /// **'{weight} {unit} × {reps}'**
  String weightTimesReps(String weight, String unit, int reps);

  /// No description provided for @estimatedOneRepMaxValue.
  ///
  /// In en, this message translates to:
  /// **'e1RM {weight} {unit}'**
  String estimatedOneRepMaxValue(String weight, String unit);

  /// No description provided for @estimatedOneRepMaxTrend.
  ///
  /// In en, this message translates to:
  /// **'Estimated 1RM over time'**
  String get estimatedOneRepMaxTrend;

  /// No description provided for @needTwoEntries.
  ///
  /// In en, this message translates to:
  /// **'Add at least two entries to see a trend'**
  String get needTwoEntries;

  /// No description provided for @liftHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get liftHistory;

  /// No description provided for @repsAtWeight.
  ///
  /// In en, this message translates to:
  /// **'{reps} × {weight} {unit}'**
  String repsAtWeight(int reps, String weight, String unit);

  /// No description provided for @newPr.
  ///
  /// In en, this message translates to:
  /// **'NEW PR'**
  String get newPr;

  /// No description provided for @strengthTools.
  ///
  /// In en, this message translates to:
  /// **'Percentages & plates'**
  String get strengthTools;

  /// No description provided for @percentagesOf.
  ///
  /// In en, this message translates to:
  /// **'Percentages of {weight} {unit}'**
  String percentagesOf(String weight, String unit);

  /// No description provided for @repMaxes.
  ///
  /// In en, this message translates to:
  /// **'Best weight per rep count'**
  String get repMaxes;

  /// No description provided for @repMaxLabel.
  ///
  /// In en, this message translates to:
  /// **'{reps}RM'**
  String repMaxLabel(int reps);

  /// No description provided for @plateCalculator.
  ///
  /// In en, this message translates to:
  /// **'Plate calculator'**
  String get plateCalculator;

  /// No description provided for @targetWeight.
  ///
  /// In en, this message translates to:
  /// **'Target ({unit})'**
  String targetWeight(String unit);

  /// No description provided for @barWeight.
  ///
  /// In en, this message translates to:
  /// **'{weight} {unit} bar'**
  String barWeight(String weight, String unit);

  /// No description provided for @plateCalculatorHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a target weight to see the plates for each side.'**
  String get plateCalculatorHint;

  /// No description provided for @targetBelowBar.
  ///
  /// In en, this message translates to:
  /// **'The target is lighter than the bar.'**
  String get targetBelowBar;

  /// No description provided for @emptyBar.
  ///
  /// In en, this message translates to:
  /// **'Empty bar'**
  String get emptyBar;

  /// No description provided for @platesPerSide.
  ///
  /// In en, this message translates to:
  /// **'Per side: {plates}'**
  String platesPerSide(String plates);

  /// No description provided for @closestLoad.
  ///
  /// In en, this message translates to:
  /// **'Closest possible load: {weight} {unit}'**
  String closestLoad(String weight, String unit);

  /// No description provided for @bestWithScore.
  ///
  /// In en, this message translates to:
  /// **'Best {score}'**
  String bestWithScore(String score);

  /// No description provided for @notDoneYet.
  ///
  /// In en, this message translates to:
  /// **'Not done yet'**
  String get notDoneYet;

  /// No description provided for @repsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} reps'**
  String repsCount(int count);

  /// No description provided for @totalDuration.
  ///
  /// In en, this message translates to:
  /// **'Total {time}'**
  String totalDuration(String time);

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @features.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get features;

  /// No description provided for @showStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stats tab'**
  String get showStatsTitle;

  /// No description provided for @showStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log lifts and track PRs, estimated 1RM, percentages and plates.'**
  String get showStatsSubtitle;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get appVersion;

  /// No description provided for @preferredLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get preferredLanguage;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemLanguage;

  /// No description provided for @englishLanguage.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get englishLanguage;

  /// No description provided for @germanLanguage.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get germanLanguage;

  /// No description provided for @weightUnit.
  ///
  /// In en, this message translates to:
  /// **'Weight unit'**
  String get weightUnit;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @backupDescription.
  ///
  /// In en, this message translates to:
  /// **'Export your lifts and workouts as CSV files, or import a previous export. Imported entries replace entries with the same ID.'**
  String get backupDescription;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @importCsv.
  ///
  /// In en, this message translates to:
  /// **'Import CSV'**
  String get importCsv;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// No description provided for @importUnrecognized.
  ///
  /// In en, this message translates to:
  /// **'This file is not a WODRepLog export.'**
  String get importUnrecognized;

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'Imported {lifts} lifts, {workouts} workouts and {qualifiers} qualifier attempts ({skipped} rows skipped).'**
  String importSummary(int lifts, int workouts, int qualifiers, int skipped);

  /// No description provided for @tabQualifiers.
  ///
  /// In en, this message translates to:
  /// **'Qualifiers'**
  String get tabQualifiers;

  /// No description provided for @qualifiersTitle.
  ///
  /// In en, this message translates to:
  /// **'Qualifiers'**
  String get qualifiersTitle;

  /// No description provided for @qualifiersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open and qualifier attempts. Tap one to edit it, swipe left to delete.'**
  String get qualifiersSubtitle;

  /// No description provided for @noQualifiersYet.
  ///
  /// In en, this message translates to:
  /// **'No qualifier workouts yet. Log your first attempt.'**
  String get noQualifiersYet;

  /// No description provided for @addQualifier.
  ///
  /// In en, this message translates to:
  /// **'Log attempt'**
  String get addQualifier;

  /// No description provided for @editQualifier.
  ///
  /// In en, this message translates to:
  /// **'Edit attempt'**
  String get editQualifier;

  /// No description provided for @saveQualifier.
  ///
  /// In en, this message translates to:
  /// **'Save attempt'**
  String get saveQualifier;

  /// No description provided for @deleteQualifierConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this attempt at {workout}?'**
  String deleteQualifierConfirm(String workout);

  /// No description provided for @qualifierEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get qualifierEvent;

  /// No description provided for @qualifierEventHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Open 2026'**
  String get qualifierEventHint;

  /// No description provided for @enterEvent.
  ///
  /// In en, this message translates to:
  /// **'Enter the event'**
  String get enterEvent;

  /// No description provided for @qualifierWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get qualifierWorkout;

  /// No description provided for @qualifierWorkoutHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 26.1'**
  String get qualifierWorkoutHint;

  /// No description provided for @enterWorkout.
  ///
  /// In en, this message translates to:
  /// **'Enter the workout'**
  String get enterWorkout;

  /// No description provided for @division.
  ///
  /// In en, this message translates to:
  /// **'Division'**
  String get division;

  /// No description provided for @divisionRx.
  ///
  /// In en, this message translates to:
  /// **'Rx'**
  String get divisionRx;

  /// No description provided for @divisionScaled.
  ///
  /// In en, this message translates to:
  /// **'Scaled'**
  String get divisionScaled;

  /// No description provided for @divisionFoundations.
  ///
  /// In en, this message translates to:
  /// **'Foundations'**
  String get divisionFoundations;

  /// No description provided for @scoredBy.
  ///
  /// In en, this message translates to:
  /// **'Scored by'**
  String get scoredBy;

  /// No description provided for @scoreTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get scoreTime;

  /// No description provided for @scoreReps.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get scoreReps;

  /// No description provided for @scoreRoundsReps.
  ///
  /// In en, this message translates to:
  /// **'Rounds + reps'**
  String get scoreRoundsReps;

  /// No description provided for @scoreLoad.
  ///
  /// In en, this message translates to:
  /// **'Load'**
  String get scoreLoad;

  /// No description provided for @enterTime.
  ///
  /// In en, this message translates to:
  /// **'Enter a time like 12:34'**
  String get enterTime;

  /// No description provided for @hitTimeCap.
  ///
  /// In en, this message translates to:
  /// **'Hit the time cap'**
  String get hitTimeCap;

  /// No description provided for @repsAtCap.
  ///
  /// In en, this message translates to:
  /// **'Reps at the cap'**
  String get repsAtCap;

  /// No description provided for @enterRounds.
  ///
  /// In en, this message translates to:
  /// **'Enter rounds'**
  String get enterRounds;

  /// No description provided for @tiebreakOptional.
  ///
  /// In en, this message translates to:
  /// **'Tiebreak (optional, mm:ss)'**
  String get tiebreakOptional;

  /// No description provided for @tiebreakValue.
  ///
  /// In en, this message translates to:
  /// **'TB {time}'**
  String tiebreakValue(String time);

  /// No description provided for @cappedScore.
  ///
  /// In en, this message translates to:
  /// **'CAP + {reps}'**
  String cappedScore(int reps);

  /// No description provided for @submitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get submitted;

  /// No description provided for @submittedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This score went to the leaderboard.'**
  String get submittedSubtitle;

  /// No description provided for @showQualifiersTitle.
  ///
  /// In en, this message translates to:
  /// **'Qualifiers tab'**
  String get showQualifiersTitle;

  /// No description provided for @recordAttempt.
  ///
  /// In en, this message translates to:
  /// **'Record attempt'**
  String get recordAttempt;

  /// No description provided for @attemptSaved.
  ///
  /// In en, this message translates to:
  /// **'Attempt saved'**
  String get attemptSaved;

  /// No description provided for @timerFormat.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get timerFormat;

  /// No description provided for @showQualifiersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log Open and qualifier attempts with division and leaderboard status.'**
  String get showQualifiersSubtitle;

  /// No description provided for @barPathTitle.
  ///
  /// In en, this message translates to:
  /// **'Bar path'**
  String get barPathTitle;

  /// No description provided for @barPathDescription.
  ///
  /// In en, this message translates to:
  /// **'Film a lift from the side and see how straight the bar moved'**
  String get barPathDescription;

  /// No description provided for @barPathProcessing.
  ///
  /// In en, this message translates to:
  /// **'Drawing the bar path…'**
  String get barPathProcessing;

  /// No description provided for @barPathHorizontalRange.
  ///
  /// In en, this message translates to:
  /// **'Horizontal range'**
  String get barPathHorizontalRange;

  /// No description provided for @barPathMaxLeft.
  ///
  /// In en, this message translates to:
  /// **'Max left'**
  String get barPathMaxLeft;

  /// No description provided for @barPathMaxRight.
  ///
  /// In en, this message translates to:
  /// **'Max right'**
  String get barPathMaxRight;

  /// No description provided for @barPathVerticalTravel.
  ///
  /// In en, this message translates to:
  /// **'Vertical travel'**
  String get barPathVerticalTravel;

  /// No description provided for @barPathPeakSpeed.
  ///
  /// In en, this message translates to:
  /// **'Peak bar speed'**
  String get barPathPeakSpeed;

  /// No description provided for @barPathNoData.
  ///
  /// In en, this message translates to:
  /// **'No plate was tracked in this video. Film from the side with the whole plate in view.'**
  String get barPathNoData;

  /// No description provided for @barPathPlateNote.
  ///
  /// In en, this message translates to:
  /// **'Measured against a standard 45 cm plate.'**
  String get barPathPlateNote;

  /// No description provided for @barPathFilmAgain.
  ///
  /// In en, this message translates to:
  /// **'Film again'**
  String get barPathFilmAgain;

  /// No description provided for @youtubeUploadTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload to YouTube'**
  String get youtubeUploadTitle;

  /// No description provided for @youtubeUploadBody.
  ///
  /// In en, this message translates to:
  /// **'Share this recording with the YouTube app. You set the title and privacy there.'**
  String get youtubeUploadBody;

  /// No description provided for @youtubeWithOverlay.
  ///
  /// In en, this message translates to:
  /// **'With overlay'**
  String get youtubeWithOverlay;

  /// No description provided for @youtubeWithoutOverlay.
  ///
  /// In en, this message translates to:
  /// **'Without overlay'**
  String get youtubeWithoutOverlay;

  /// No description provided for @youtubeUploadVideo.
  ///
  /// In en, this message translates to:
  /// **'Upload video'**
  String get youtubeUploadVideo;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @youtubeShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open YouTube: {error}'**
  String youtubeShareFailed(String error);

  /// No description provided for @barPathFilmHint.
  ///
  /// In en, this message translates to:
  /// **'Film from the side with the whole lift in view. You pick the plate afterwards.'**
  String get barPathFilmHint;

  /// No description provided for @barPathPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Tap the plate'**
  String get barPathPickTitle;

  /// No description provided for @barPathPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the video…'**
  String get barPathPreparing;

  /// No description provided for @barPathPickHint.
  ///
  /// In en, this message translates to:
  /// **'Find a frame where the plate is clearly visible and tap its centre.'**
  String get barPathPickHint;

  /// No description provided for @barPathPlateSelected.
  ///
  /// In en, this message translates to:
  /// **'Plate selected. Wrong one? Tap the right plate.'**
  String get barPathPlateSelected;

  /// No description provided for @barPathNoPlateThere.
  ///
  /// In en, this message translates to:
  /// **'No plate found there. Tap the centre of the plate.'**
  String get barPathNoPlateThere;

  /// No description provided for @barPathTrim.
  ///
  /// In en, this message translates to:
  /// **'Analyse from {start} to {end}'**
  String barPathTrim(String start, String end);

  /// No description provided for @barPathPreviousFrame.
  ///
  /// In en, this message translates to:
  /// **'Previous frame'**
  String get barPathPreviousFrame;

  /// No description provided for @barPathNextFrame.
  ///
  /// In en, this message translates to:
  /// **'Next frame'**
  String get barPathNextFrame;

  /// No description provided for @barPathAnalyse.
  ///
  /// In en, this message translates to:
  /// **'Analyse'**
  String get barPathAnalyse;

  /// No description provided for @barPathAnalysing.
  ///
  /// In en, this message translates to:
  /// **'Following the plate…'**
  String get barPathAnalysing;

  /// No description provided for @barPathPlateOutsideRange.
  ///
  /// In en, this message translates to:
  /// **'The plate was picked outside the analysed part. Pick it again or widen the range.'**
  String get barPathPlateOutsideRange;

  /// No description provided for @barPathDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this video?'**
  String get barPathDiscardTitle;

  /// No description provided for @barPathDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'It has not been analysed or saved yet.'**
  String get barPathDiscardBody;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @barPathUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bar path analysis is not available on this device.'**
  String get barPathUnsupported;

  /// No description provided for @barPathDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'The video could not be read: {error}'**
  String barPathDecodeFailed(String error);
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
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
