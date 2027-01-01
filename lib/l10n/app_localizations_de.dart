// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'WODRepLog';

  @override
  String get tabWorkout => 'Workout';

  @override
  String get tabHistory => 'Verlauf';

  @override
  String get tabStats => 'Statistik';

  @override
  String get settings => 'Einstellungen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get delete => 'Löschen';

  @override
  String get done => 'Fertig';

  @override
  String get leave => 'Verlassen';

  @override
  String get notes => 'Notizen';

  @override
  String get notesHint => 'Wie lief es? Skalierung, Gewichte…';

  @override
  String get chooseFormatTitle => 'Was steht heute an?';

  @override
  String get chooseFormatSubtitle =>
      'Wähle ein Format und passe es im nächsten Schritt an.';

  @override
  String get amrapTitle => 'AMRAP';

  @override
  String get amrapDescription => 'So viele Runden wie möglich';

  @override
  String get emomTitle => 'EMOM';

  @override
  String get emomDescription => 'Jede Minute auf die Minute';

  @override
  String get forTimeTitle => 'For Time';

  @override
  String get forTimeDescription => 'Gegen die Uhr, dann Ziel tippen';

  @override
  String get tabataTitle => 'Tabata';

  @override
  String get tabataDescription => 'Arbeits- und Pausenintervalle';

  @override
  String get benchmarks => 'Benchmarks';

  @override
  String get myWorkouts => 'Meine Workouts';

  @override
  String deletePresetConfirm(String name) {
    return 'Das gespeicherte Workout „$name“ löschen?';
  }

  @override
  String capLabel(String time) {
    return 'Limit $time';
  }

  @override
  String get workoutName => 'Workout-Name';

  @override
  String get duration => 'Dauer';

  @override
  String get durationHelper => 'Gesamtzeit auf der Uhr.';

  @override
  String get timeCap => 'Zeitlimit';

  @override
  String get timeCapHelper =>
      'Hier stoppt die Uhr, falls du noch nicht fertig bist.';

  @override
  String get rounds => 'Runden';

  @override
  String get roundsHelper => 'Gesamtzahl der Arbeitsintervalle.';

  @override
  String get tabataRoundsHelper => 'Anzahl der Arbeits- und Pausenzyklen.';

  @override
  String get intervalLength => 'Intervalllänge';

  @override
  String get intervalLengthHelper => 'Minuten und Sekunden pro Runde.';

  @override
  String get workInterval => 'Arbeitsintervall';

  @override
  String get workIntervalHelper => 'Minuten und Sekunden Belastung.';

  @override
  String get restInterval => 'Pausenintervall';

  @override
  String get restIntervalHelper => 'Erholung zwischen den Runden.';

  @override
  String get countdownSeconds => 'Countdown (Sekunden)';

  @override
  String get countdownCaption =>
      'Zeit zum Bereitmachen, bevor die Uhr startet.';

  @override
  String get invalidTimer => 'Lege eine Dauer und mindestens eine Runde fest.';

  @override
  String get startTimer => 'Timer starten';

  @override
  String get startRecording => 'Kamera öffnen';

  @override
  String get saveAsPreset => 'Workout speichern';

  @override
  String get presetSaved => 'Workout gespeichert';

  @override
  String get recordProofTitle => 'Nachweisvideo aufnehmen';

  @override
  String get recordProofSubtitle =>
      'Filme das Workout mit Athlet, Event und Timer direkt im Video.';

  @override
  String get noCamera => 'Auf diesem Gerät ist keine Kamera verfügbar.';

  @override
  String get athleteName => 'Name des Athleten';

  @override
  String get athleteNameHint => 'z. B. Sam Briggs';

  @override
  String get eventName => 'Eventname';

  @override
  String get eventNameHint => 'z. B. Wodapalooza Qualifier';

  @override
  String get getReady => 'Bereit machen';

  @override
  String get pause => 'Pause';

  @override
  String get paused => 'Pausiert';

  @override
  String get resume => 'Fortsetzen';

  @override
  String get reset => 'Zurücksetzen';

  @override
  String get restart => 'Neu starten';

  @override
  String get endWorkout => 'Beenden';

  @override
  String get finishWorkout => 'Ziel';

  @override
  String get removeRound => 'Eine Runde entfernen';

  @override
  String roundCounter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Runden',
      one: '1 Runde',
    );
    return '$_temp0';
  }

  @override
  String get leaveWorkoutConfirm =>
      'Das Workout läuft noch. Verlassen und verwerfen?';

  @override
  String get work => 'Arbeit';

  @override
  String get rest => 'Pause';

  @override
  String get round => 'Runde';

  @override
  String get complete => 'Abgeschlossen';

  @override
  String get elapsed => 'Vergangen';

  @override
  String get elapsedLowercase => 'vergangen';

  @override
  String get remaining => 'Verbleibend';

  @override
  String get remainingLowercase => 'verbleibend';

  @override
  String get nextStartLabel => 'Nächster Start';

  @override
  String get countdown => 'Countdown';

  @override
  String get startsIn => 'Start in';

  @override
  String get status => 'Status';

  @override
  String get finalTime => 'Endzeit';

  @override
  String get athlete => 'Athlet';

  @override
  String get event => 'Event';

  @override
  String get workout => 'Workout';

  @override
  String get start => 'Start';

  @override
  String get stop => 'Stopp';

  @override
  String get rec => 'REC';

  @override
  String get saving => 'SPEICHERN';

  @override
  String get switchCamera => 'Kamera wechseln';

  @override
  String get failedInitializeCamera =>
      'Die Kamera konnte nicht gestartet werden.';

  @override
  String get tryAgain => 'Erneut versuchen';

  @override
  String get errorDetails => 'Details';

  @override
  String errorStartingRecording(String error) {
    return 'Fehler beim Starten der Videoaufnahme: $error';
  }

  @override
  String errorStoppingRecording(String error) {
    return 'Fehler beim Stoppen der Videoaufnahme: $error';
  }

  @override
  String get videoSaved => 'Video mit Overlay in der Galerie gespeichert';

  @override
  String get videoSavedPlain => 'Video in der Galerie gespeichert';

  @override
  String get videoSavedWithoutOverlay =>
      'Das Overlay konnte nicht eingefügt werden. Das Originalvideo wurde in der Galerie gespeichert.';

  @override
  String videoKeptLocally(String path) {
    return 'Speichern in der Galerie fehlgeschlagen. Das Video liegt unter $path';
  }

  @override
  String get saveResult => 'Ergebnis speichern';

  @override
  String get editResult => 'Ergebnis bearbeiten';

  @override
  String get resultSaved => 'Ergebnis gespeichert';

  @override
  String get cappedQuestion => 'Zeitlimit erreicht';

  @override
  String get capped => 'Limit erreicht';

  @override
  String get finishTime => 'Endzeit (mm:ss)';

  @override
  String get invalidTime => 'Gib eine Zeit wie 07:32 ein';

  @override
  String get extraReps => 'Zusätzliche Wdh.';

  @override
  String roundsAndReps(int rounds, int reps) {
    return '$rounds Runden + $reps Wdh.';
  }

  @override
  String completedIn(String time) {
    return 'Absolviert in $time';
  }

  @override
  String get historyTitle => 'Verlauf';

  @override
  String get historySubtitle =>
      'Tippe auf ein Workout, um es zu bearbeiten. Nach links wischen zum Löschen.';

  @override
  String get noWorkoutsYet =>
      'Noch keine Workouts gespeichert. Beende einen Timer, um dein erstes Ergebnis zu speichern.';

  @override
  String deleteResultConfirm(String name) {
    return 'Dieses Ergebnis für „$name“ löschen?';
  }

  @override
  String get bestScore => 'Bestwert';

  @override
  String get videoRecorded => 'Video aufgenommen';

  @override
  String get liftProgress => 'Kraftentwicklung';

  @override
  String get addLift => 'Übung hinzufügen';

  @override
  String get editLift => 'Übung bearbeiten';

  @override
  String get saveLift => 'Übung speichern';

  @override
  String get chooseLift => 'Übung wählen';

  @override
  String weightIn(String unit) {
    return 'Gewicht ($unit)';
  }

  @override
  String get reps => 'Wdh.';

  @override
  String get enterWeight => 'Gib ein Gewicht ein';

  @override
  String get enterReps => 'Gib Wiederholungen ein';

  @override
  String get deleteLiftConfirm => 'Diesen Eintrag löschen?';

  @override
  String get noLiftsYet => 'Noch keine Übungen erfasst';

  @override
  String get searchLifts => 'Übungen suchen';

  @override
  String get clearSearch => 'Suche löschen';

  @override
  String get noMatchingLifts => 'Keine passenden Übungen';

  @override
  String get rangeAll => 'Alle';

  @override
  String get rangeYear => '1 Jahr';

  @override
  String get rangeSixMonths => '6 Monate';

  @override
  String get rangeThreeMonths => '3 Monate';

  @override
  String get currentPr => 'Aktuelle Bestleistung';

  @override
  String weightTimesReps(String weight, String unit, int reps) {
    return '$weight $unit × $reps';
  }

  @override
  String estimatedOneRepMaxValue(String weight, String unit) {
    return 'e1RM $weight $unit';
  }

  @override
  String get estimatedOneRepMaxTrend => 'Geschätztes 1RM im Verlauf';

  @override
  String get needTwoEntries =>
      'Mindestens zwei Einträge für einen Verlauf nötig';

  @override
  String get liftHistory => 'Verlauf';

  @override
  String repsAtWeight(int reps, String weight, String unit) {
    return '$reps × $weight $unit';
  }

  @override
  String get newPr => 'NEUE BL';

  @override
  String get strengthTools => 'Prozente & Scheiben';

  @override
  String percentagesOf(String weight, String unit) {
    return 'Prozente von $weight $unit';
  }

  @override
  String get repMaxes => 'Bestes Gewicht pro Wiederholungszahl';

  @override
  String repMaxLabel(int reps) {
    return '${reps}RM';
  }

  @override
  String get plateCalculator => 'Scheibenrechner';

  @override
  String targetWeight(String unit) {
    return 'Ziel ($unit)';
  }

  @override
  String barWeight(String weight, String unit) {
    return '$weight $unit Stange';
  }

  @override
  String get plateCalculatorHint =>
      'Gib ein Zielgewicht ein, um die Scheiben pro Seite zu sehen.';

  @override
  String get targetBelowBar => 'Das Ziel ist leichter als die Stange.';

  @override
  String get emptyBar => 'Leere Stange';

  @override
  String platesPerSide(String plates) {
    return 'Pro Seite: $plates';
  }

  @override
  String closestLoad(String weight, String unit) {
    return 'Nächstmögliche Last: $weight $unit';
  }

  @override
  String bestWithScore(String score) {
    return 'Bestwert $score';
  }

  @override
  String get notDoneYet => 'Noch nicht gemacht';

  @override
  String repsCount(int count) {
    return '$count Wdh.';
  }

  @override
  String totalDuration(String time) {
    return 'Gesamt $time';
  }

  @override
  String get profile => 'Profil';

  @override
  String get features => 'Funktionen';

  @override
  String get showStatsTitle => 'Statistik-Tab';

  @override
  String get showStatsSubtitle =>
      'Übungen erfassen und Bestleistungen, geschätztes 1RM, Prozente und Scheiben verfolgen.';

  @override
  String get about => 'Über die App';

  @override
  String get appVersion => 'App-Version';

  @override
  String get preferredLanguage => 'Sprache';

  @override
  String get systemLanguage => 'System';

  @override
  String get englishLanguage => 'Englisch';

  @override
  String get germanLanguage => 'Deutsch';

  @override
  String get weightUnit => 'Gewichtseinheit';

  @override
  String get backup => 'Sicherung';

  @override
  String get backupDescription =>
      'Exportiere Übungen und Workouts als CSV-Dateien oder importiere einen früheren Export. Importierte Einträge ersetzen Einträge mit derselben ID.';

  @override
  String get exportCsv => 'CSV exportieren';

  @override
  String get importCsv => 'CSV importieren';

  @override
  String exportFailed(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import fehlgeschlagen: $error';
  }

  @override
  String get importUnrecognized => 'Diese Datei ist kein WODRepLog-Export.';

  @override
  String importSummary(int lifts, int workouts, int qualifiers, int skipped) {
    return '$lifts Übungen, $workouts Workouts und $qualifiers Qualifikationsversuche importiert ($skipped Zeilen übersprungen).';
  }

  @override
  String get tabQualifiers => 'Quali';

  @override
  String get qualifiersTitle => 'Qualifikation';

  @override
  String get qualifiersSubtitle =>
      'Open- und Qualifikationsversuche. Tippe zum Bearbeiten, wische nach links zum Löschen.';

  @override
  String get noQualifiersYet =>
      'Noch keine Qualifikations-Workouts. Trage deinen ersten Versuch ein.';

  @override
  String get addQualifier => 'Versuch eintragen';

  @override
  String get editQualifier => 'Versuch bearbeiten';

  @override
  String get saveQualifier => 'Versuch speichern';

  @override
  String deleteQualifierConfirm(String workout) {
    return 'Diesen Versuch von $workout löschen?';
  }

  @override
  String get qualifierEvent => 'Event';

  @override
  String get qualifierEventHint => 'z. B. Open 2026';

  @override
  String get enterEvent => 'Gib das Event ein';

  @override
  String get qualifierWorkout => 'Workout';

  @override
  String get qualifierWorkoutHint => 'z. B. 26.1';

  @override
  String get enterWorkout => 'Gib das Workout ein';

  @override
  String get division => 'Division';

  @override
  String get divisionRx => 'Rx';

  @override
  String get divisionScaled => 'Scaled';

  @override
  String get divisionFoundations => 'Foundations';

  @override
  String get scoredBy => 'Wertung';

  @override
  String get scoreTime => 'Zeit';

  @override
  String get scoreReps => 'Wdh.';

  @override
  String get scoreRoundsReps => 'Runden + Wdh.';

  @override
  String get scoreLoad => 'Last';

  @override
  String get enterTime => 'Gib eine Zeit wie 12:34 ein';

  @override
  String get hitTimeCap => 'Zeitlimit erreicht';

  @override
  String get repsAtCap => 'Wdh. beim Limit';

  @override
  String get enterRounds => 'Gib Runden ein';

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
  String get submitted => 'Eingereicht';

  @override
  String get submittedSubtitle => 'Dieser Score steht im Leaderboard.';

  @override
  String get showQualifiersTitle => 'Qualifikations-Tab';

  @override
  String get recordAttempt => 'Versuch aufnehmen';

  @override
  String get attemptSaved => 'Versuch gespeichert';

  @override
  String get timerFormat => 'Timer';

  @override
  String get showQualifiersSubtitle =>
      'Open- und Qualifikationsversuche mit Division und Leaderboard-Status erfassen.';

  @override
  String get barPathTitle => 'Stangenweg';

  @override
  String get barPathDescription =>
      'Filme einen Lift von der Seite und sieh, wie gerade die Stange lief';

  @override
  String get barPathProcessing => 'Stangenweg wird gezeichnet…';

  @override
  String get barPathHorizontalRange => 'Horizontale Spanne';

  @override
  String get barPathMaxLeft => 'Max. links';

  @override
  String get barPathMaxRight => 'Max. rechts';

  @override
  String get barPathVerticalTravel => 'Vertikaler Weg';

  @override
  String get barPathPeakSpeed => 'Max. Stangentempo';

  @override
  String get barPathNoData =>
      'In diesem Video wurde keine Scheibe verfolgt. Filme von der Seite mit der ganzen Scheibe im Bild.';

  @override
  String get barPathPlateNote => 'Gemessen an einer 45-cm-Standardscheibe.';

  @override
  String get barPathFilmAgain => 'Nochmal filmen';

  @override
  String get youtubeUploadTitle => 'Auf YouTube hochladen';

  @override
  String get youtubeUploadBody =>
      'Teile diese Aufnahme mit der YouTube-App. Titel und Sichtbarkeit legst du dort fest.';

  @override
  String get youtubeWithOverlay => 'Mit Overlay';

  @override
  String get youtubeWithoutOverlay => 'Ohne Overlay';

  @override
  String get youtubeUploadVideo => 'Video hochladen';

  @override
  String get notNow => 'Nicht jetzt';

  @override
  String youtubeShareFailed(String error) {
    return 'YouTube konnte nicht geöffnet werden: $error';
  }

  @override
  String get barPathFilmHint =>
      'Filme von der Seite, mit dem ganzen Lift im Bild. Die Scheibe wählst du danach aus.';

  @override
  String get barPathPickTitle => 'Tippe auf die Scheibe';

  @override
  String get barPathPreparing => 'Video wird vorbereitet…';

  @override
  String get barPathPickHint =>
      'Suche ein Bild, auf dem die Scheibe gut zu sehen ist, und tippe auf ihre Mitte.';

  @override
  String get barPathPlateSelected =>
      'Scheibe gewählt. Falsche? Tippe auf die richtige.';

  @override
  String get barPathNoPlateThere =>
      'Dort wurde keine Scheibe gefunden. Tippe auf die Mitte der Scheibe.';

  @override
  String barPathTrim(String start, String end) {
    return 'Auswerten von $start bis $end';
  }

  @override
  String get barPathPreviousFrame => 'Vorheriges Bild';

  @override
  String get barPathNextFrame => 'Nächstes Bild';

  @override
  String get barPathAnalyse => 'Auswerten';

  @override
  String get barPathAnalysing => 'Scheibe wird verfolgt…';

  @override
  String get barPathPlateOutsideRange =>
      'Die Scheibe wurde ausserhalb des ausgewerteten Teils gewählt. Wähle sie neu oder erweitere den Bereich.';

  @override
  String get barPathDiscardTitle => 'Video verwerfen?';

  @override
  String get barPathDiscardBody =>
      'Es wurde noch nicht ausgewertet oder gespeichert.';

  @override
  String get discard => 'Verwerfen';

  @override
  String get barPathUnsupported =>
      'Die Stangenweg-Analyse ist auf diesem Gerät nicht verfügbar.';

  @override
  String barPathDecodeFailed(String error) {
    return 'Das Video konnte nicht gelesen werden: $error';
  }
}
