// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'WODRepLog';

  @override
  String get tabWorkout => 'Workout';

  @override
  String get tabHistory => 'History';

  @override
  String get tabStats => 'Stats';

  @override
  String get settings => 'Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get done => 'Done';

  @override
  String get leave => 'Leave';

  @override
  String get notes => 'Notes';

  @override
  String get notesHint => 'How did it feel? Scaling, weights used…';

  @override
  String get chooseFormatTitle => 'What\'s the workout today?';

  @override
  String get chooseFormatSubtitle =>
      'Pick a format. Adjust it on the next screen.';

  @override
  String get amrapTitle => 'AMRAP';

  @override
  String get amrapDescription => 'As many rounds as possible';

  @override
  String get emomTitle => 'EMOM';

  @override
  String get emomDescription => 'Every minute on the minute';

  @override
  String get forTimeTitle => 'For Time';

  @override
  String get forTimeDescription => 'Race the clock, tap finish';

  @override
  String get tabataTitle => 'Tabata';

  @override
  String get tabataDescription => 'Work and rest intervals';

  @override
  String get benchmarks => 'Benchmarks';

  @override
  String get myWorkouts => 'My workouts';

  @override
  String deletePresetConfirm(String name) {
    return 'Delete the saved workout \"$name\"?';
  }

  @override
  String capLabel(String time) {
    return '$time cap';
  }

  @override
  String get workoutName => 'Workout name';

  @override
  String get duration => 'Duration';

  @override
  String get durationHelper => 'Total time on the clock.';

  @override
  String get timeCap => 'Time cap';

  @override
  String get timeCapHelper => 'The clock stops here if you have not finished.';

  @override
  String get rounds => 'Rounds';

  @override
  String get roundsHelper => 'Total work intervals.';

  @override
  String get tabataRoundsHelper => 'Number of work and rest cycles.';

  @override
  String get intervalLength => 'Interval length';

  @override
  String get intervalLengthHelper => 'Minutes and seconds per round.';

  @override
  String get workInterval => 'Work interval';

  @override
  String get workIntervalHelper => 'Minutes and seconds of effort.';

  @override
  String get restInterval => 'Rest interval';

  @override
  String get restIntervalHelper => 'Recovery between rounds.';

  @override
  String get countdownSeconds => 'Countdown (seconds)';

  @override
  String get countdownCaption => 'Time to get set before the clock starts.';

  @override
  String get invalidTimer => 'Set a duration and at least one round.';

  @override
  String get startTimer => 'Start timer';

  @override
  String get startRecording => 'Open camera';

  @override
  String get saveAsPreset => 'Save workout';

  @override
  String get presetSaved => 'Workout saved';

  @override
  String get recordProofTitle => 'Record proof video';

  @override
  String get recordProofSubtitle =>
      'Film the workout with athlete, event and timer burned into the video.';

  @override
  String get noCamera => 'No camera available on this device.';

  @override
  String get athleteName => 'Athlete name';

  @override
  String get athleteNameHint => 'e.g. Sam Briggs';

  @override
  String get eventName => 'Event name';

  @override
  String get eventNameHint => 'e.g. Wodapalooza Qualifier';

  @override
  String get getReady => 'Get ready';

  @override
  String get pause => 'Pause';

  @override
  String get paused => 'Paused';

  @override
  String get resume => 'Resume';

  @override
  String get reset => 'Reset';

  @override
  String get restart => 'Restart';

  @override
  String get endWorkout => 'End';

  @override
  String get finishWorkout => 'Finish';

  @override
  String get removeRound => 'Remove a round';

  @override
  String roundCounter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rounds',
      one: '1 round',
    );
    return '$_temp0';
  }

  @override
  String get leaveWorkoutConfirm =>
      'The workout is still running. Leave and discard it?';

  @override
  String get work => 'Work';

  @override
  String get rest => 'Rest';

  @override
  String get round => 'Round';

  @override
  String get complete => 'Complete';

  @override
  String get elapsed => 'Elapsed';

  @override
  String get elapsedLowercase => 'elapsed';

  @override
  String get remaining => 'Remaining';

  @override
  String get remainingLowercase => 'remaining';

  @override
  String get nextStartLabel => 'Next start';

  @override
  String get countdown => 'Countdown';

  @override
  String get startsIn => 'Starts in';

  @override
  String get status => 'Status';

  @override
  String get finalTime => 'Final time';

  @override
  String get athlete => 'Athlete';

  @override
  String get event => 'Event';

  @override
  String get workout => 'Workout';

  @override
  String get start => 'Start';

  @override
  String get stop => 'Stop';

  @override
  String get rec => 'REC';

  @override
  String get saving => 'SAVING';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get failedInitializeCamera => 'The camera could not be started.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get errorDetails => 'Details';

  @override
  String errorStartingRecording(String error) {
    return 'Error starting video recording: $error';
  }

  @override
  String errorStoppingRecording(String error) {
    return 'Error stopping video recording: $error';
  }

  @override
  String get videoSaved => 'Video with overlay saved to the gallery';

  @override
  String get videoSavedPlain => 'Video saved to the gallery';

  @override
  String get videoSavedWithoutOverlay =>
      'The overlay could not be added. The original video was saved to the gallery.';

  @override
  String videoKeptLocally(String path) {
    return 'Could not save to the gallery. The video is kept at $path';
  }

  @override
  String get saveResult => 'Save result';

  @override
  String get editResult => 'Edit result';

  @override
  String get resultSaved => 'Result saved';

  @override
  String get cappedQuestion => 'Hit the time cap';

  @override
  String get capped => 'Capped';

  @override
  String get finishTime => 'Finish time (mm:ss)';

  @override
  String get invalidTime => 'Enter a time like 07:32';

  @override
  String get extraReps => 'Extra reps';

  @override
  String roundsAndReps(int rounds, int reps) {
    return '$rounds rounds + $reps reps';
  }

  @override
  String completedIn(String time) {
    return 'Completed in $time';
  }

  @override
  String get historyTitle => 'History';

  @override
  String get historySubtitle =>
      'Tap a workout to edit it. Swipe left to delete.';

  @override
  String get noWorkoutsYet =>
      'No workouts logged yet. Finish a timer to save your first result.';

  @override
  String deleteResultConfirm(String name) {
    return 'Delete this result for \"$name\"?';
  }

  @override
  String get bestScore => 'Best';

  @override
  String get videoRecorded => 'Video recorded';

  @override
  String get liftProgress => 'Lift progress';

  @override
  String get addLift => 'Add lift';

  @override
  String get editLift => 'Edit lift';

  @override
  String get saveLift => 'Save lift';

  @override
  String get chooseLift => 'Choose a lift';

  @override
  String weightIn(String unit) {
    return 'Weight ($unit)';
  }

  @override
  String get reps => 'Reps';

  @override
  String get enterWeight => 'Enter a weight';

  @override
  String get enterReps => 'Enter reps';

  @override
  String get deleteLiftConfirm => 'Delete this lift entry?';

  @override
  String get noLiftsYet => 'No lifts recorded yet';

  @override
  String get searchLifts => 'Search lifts';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get noMatchingLifts => 'No matching lifts';

  @override
  String get rangeAll => 'All';

  @override
  String get rangeYear => '1 year';

  @override
  String get rangeSixMonths => '6 months';

  @override
  String get rangeThreeMonths => '3 months';

  @override
  String get currentPr => 'Current PR';

  @override
  String weightTimesReps(String weight, String unit, int reps) {
    return '$weight $unit × $reps';
  }

  @override
  String estimatedOneRepMaxValue(String weight, String unit) {
    return 'e1RM $weight $unit';
  }

  @override
  String get estimatedOneRepMaxTrend => 'Estimated 1RM over time';

  @override
  String get needTwoEntries => 'Add at least two entries to see a trend';

  @override
  String get liftHistory => 'History';

  @override
  String repsAtWeight(int reps, String weight, String unit) {
    return '$reps × $weight $unit';
  }

  @override
  String get newPr => 'NEW PR';

  @override
  String get strengthTools => 'Percentages & plates';

  @override
  String percentagesOf(String weight, String unit) {
    return 'Percentages of $weight $unit';
  }

  @override
  String get repMaxes => 'Best weight per rep count';

  @override
  String repMaxLabel(int reps) {
    return '${reps}RM';
  }

  @override
  String get plateCalculator => 'Plate calculator';

  @override
  String targetWeight(String unit) {
    return 'Target ($unit)';
  }

  @override
  String barWeight(String weight, String unit) {
    return '$weight $unit bar';
  }

  @override
  String get plateCalculatorHint =>
      'Enter a target weight to see the plates for each side.';

  @override
  String get targetBelowBar => 'The target is lighter than the bar.';

  @override
  String get emptyBar => 'Empty bar';

  @override
  String platesPerSide(String plates) {
    return 'Per side: $plates';
  }

  @override
  String closestLoad(String weight, String unit) {
    return 'Closest possible load: $weight $unit';
  }

  @override
  String bestWithScore(String score) {
    return 'Best $score';
  }

  @override
  String get notDoneYet => 'Not done yet';

  @override
  String repsCount(int count) {
    return '$count reps';
  }

  @override
  String totalDuration(String time) {
    return 'Total $time';
  }

  @override
  String get profile => 'Profile';

  @override
  String get features => 'Features';

  @override
  String get showStatsTitle => 'Stats tab';

  @override
  String get showStatsSubtitle =>
      'Log lifts and track PRs, estimated 1RM, percentages and plates.';

  @override
  String get about => 'About';

  @override
  String get appVersion => 'App version';

  @override
  String get preferredLanguage => 'Language';

  @override
  String get systemLanguage => 'System';

  @override
  String get englishLanguage => 'English';

  @override
  String get germanLanguage => 'German';

  @override
  String get weightUnit => 'Weight unit';

  @override
  String get backup => 'Backup';

  @override
  String get backupDescription =>
      'Export your lifts and workouts as CSV files, or import a previous export. Imported entries replace entries with the same ID.';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get importCsv => 'Import CSV';

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get importUnrecognized => 'This file is not a WODRepLog export.';

  @override
  String importSummary(int lifts, int workouts, int qualifiers, int skipped) {
    return 'Imported $lifts lifts, $workouts workouts and $qualifiers qualifier attempts ($skipped rows skipped).';
  }

  @override
  String get tabQualifiers => 'Qualifiers';

  @override
  String get qualifiersTitle => 'Qualifiers';

  @override
  String get qualifiersSubtitle =>
      'Open and qualifier attempts. Tap one to edit it, swipe left to delete.';

  @override
  String get noQualifiersYet =>
      'No qualifier workouts yet. Log your first attempt.';

  @override
  String get addQualifier => 'Log attempt';

  @override
  String get editQualifier => 'Edit attempt';

  @override
  String get saveQualifier => 'Save attempt';

  @override
  String deleteQualifierConfirm(String workout) {
    return 'Delete this attempt at $workout?';
  }

  @override
  String get qualifierEvent => 'Event';

  @override
  String get qualifierEventHint => 'e.g. Open 2026';

  @override
  String get enterEvent => 'Enter the event';

  @override
  String get qualifierWorkout => 'Workout';

  @override
  String get qualifierWorkoutHint => 'e.g. 26.1';

  @override
  String get enterWorkout => 'Enter the workout';

  @override
  String get division => 'Division';

  @override
  String get divisionRx => 'Rx';

  @override
  String get divisionScaled => 'Scaled';

  @override
  String get divisionFoundations => 'Foundations';

  @override
  String get scoredBy => 'Scored by';

  @override
  String get scoreTime => 'Time';

  @override
  String get scoreReps => 'Reps';

  @override
  String get scoreRoundsReps => 'Rounds + reps';

  @override
  String get scoreLoad => 'Load';

  @override
  String get enterTime => 'Enter a time like 12:34';

  @override
  String get hitTimeCap => 'Hit the time cap';

  @override
  String get repsAtCap => 'Reps at the cap';

  @override
  String get enterRounds => 'Enter rounds';

  @override
  String get tiebreakOptional => 'Tiebreak (optional, mm:ss)';

  @override
  String tiebreakValue(String time) {
    return 'TB $time';
  }

  @override
  String cappedScore(int reps) {
    return 'CAP + $reps';
  }

  @override
  String get submitted => 'Submitted';

  @override
  String get submittedSubtitle => 'This score went to the leaderboard.';

  @override
  String get showQualifiersTitle => 'Qualifiers tab';

  @override
  String get recordAttempt => 'Record attempt';

  @override
  String get attemptSaved => 'Attempt saved';

  @override
  String get timerFormat => 'Timer';

  @override
  String get showQualifiersSubtitle =>
      'Log Open and qualifier attempts with division and leaderboard status.';

  @override
  String get barPathTitle => 'Bar path';

  @override
  String get barPathDescription =>
      'Film a lift from the side and see how straight the bar moved';

  @override
  String get barPathProcessing => 'Drawing the bar path…';

  @override
  String get barPathHorizontalRange => 'Horizontal range';

  @override
  String get barPathMaxLeft => 'Max left';

  @override
  String get barPathMaxRight => 'Max right';

  @override
  String get barPathVerticalTravel => 'Vertical travel';

  @override
  String get barPathPeakSpeed => 'Peak bar speed';

  @override
  String get barPathNoData =>
      'No plate was tracked in this video. Film from the side with the whole plate in view.';

  @override
  String get barPathPlateNote => 'Measured against a standard 45 cm plate.';

  @override
  String get barPathFilmAgain => 'Film again';

  @override
  String get youtubeUploadTitle => 'Upload to YouTube';

  @override
  String get youtubeUploadBody =>
      'Share this recording with the YouTube app. You set the title and privacy there.';

  @override
  String get youtubeWithOverlay => 'With overlay';

  @override
  String get youtubeWithoutOverlay => 'Without overlay';

  @override
  String get youtubeUploadVideo => 'Upload video';

  @override
  String get notNow => 'Not now';

  @override
  String youtubeShareFailed(String error) {
    return 'Could not open YouTube: $error';
  }

  @override
  String get barPathFilmHint =>
      'Film from the side with the whole lift in view. You pick the plate afterwards.';

  @override
  String get barPathPickTitle => 'Tap the plate';

  @override
  String get barPathPreparing => 'Preparing the video…';

  @override
  String get barPathPickHint =>
      'Find a frame where the plate is clearly visible and tap its centre.';

  @override
  String get barPathPlateSelected =>
      'Plate selected. Wrong one? Tap the right plate.';

  @override
  String get barPathNoPlateThere =>
      'No plate found there. Tap the centre of the plate.';

  @override
  String barPathTrim(String start, String end) {
    return 'Analyse from $start to $end';
  }

  @override
  String get barPathPreviousFrame => 'Previous frame';

  @override
  String get barPathNextFrame => 'Next frame';

  @override
  String get barPathAnalyse => 'Analyse';

  @override
  String get barPathAnalysing => 'Following the plate…';

  @override
  String get barPathPlateOutsideRange =>
      'The plate was picked outside the analysed part. Pick it again or widen the range.';

  @override
  String get barPathDiscardTitle => 'Discard this video?';

  @override
  String get barPathDiscardBody => 'It has not been analysed or saved yet.';

  @override
  String get discard => 'Discard';

  @override
  String get barPathUnsupported =>
      'Bar path analysis is not available on this device.';

  @override
  String barPathDecodeFailed(String error) {
    return 'The video could not be read: $error';
  }
}
