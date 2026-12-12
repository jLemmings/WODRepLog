import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/strength_tools.dart';

/// User preferences backed by SharedPreferences.
class SettingsController extends ChangeNotifier {
  SettingsController(this._preferences);

  static const _athleteNameKey = 'athleteName';
  static const _languageCodeKey = 'languageCode';
  static const _weightUnitKey = 'weightUnit';
  static const _eventNameKey = 'recorderEventName';
  static const _countdownKey = 'recorderCountdownSeconds';
  static const _timerCountdownKey = 'timerCountdownSeconds';
  static const _recordProofKey = 'recordProof';
  static const _showStatsKey = 'showStats';
  static const _showQualifiersKey = 'showQualifiers';
  // Written by versions before 0.2; read as a fallback.
  static const _legacyRecorderAthleteKey = 'recorderAthleteName';

  final SharedPreferences _preferences;

  String get athleteName =>
      _preferences.getString(_athleteNameKey) ??
      _preferences.getString(_legacyRecorderAthleteKey) ??
      '';

  /// Null follows the system language.
  String? get languageCode => _preferences.getString(_languageCodeKey);

  WeightUnit get weightUnit =>
      WeightUnit.parse(_preferences.getString(_weightUnitKey));

  String get eventName => _preferences.getString(_eventNameKey) ?? '';

  /// Countdown before a recorded workout starts.
  int get recordingCountdownSeconds => _preferences.getInt(_countdownKey) ?? 10;

  /// Countdown before a timer-only workout starts.
  int get timerCountdownSeconds => _preferences.getInt(_timerCountdownKey) ?? 3;

  bool get recordProof => _preferences.getBool(_recordProofKey) ?? false;

  /// The Stats tab is opt-in.
  bool get showStats => _preferences.getBool(_showStatsKey) ?? false;

  /// The Qualifiers tab is shown unless turned off.
  bool get showQualifiers => _preferences.getBool(_showQualifiersKey) ?? true;

  Future<void> setAthleteName(String value) =>
      _setString(_athleteNameKey, value.trim());

  Future<void> setLanguageCode(String? value) async {
    if (value == null) {
      await _preferences.remove(_languageCodeKey);
    } else {
      await _preferences.setString(_languageCodeKey, value);
    }
    notifyListeners();
  }

  Future<void> setWeightUnit(WeightUnit unit) =>
      _setString(_weightUnitKey, unit.name);

  Future<void> setEventName(String value) =>
      _setString(_eventNameKey, value.trim());

  Future<void> setRecordingCountdownSeconds(int value) async {
    await _preferences.setInt(_countdownKey, value);
    notifyListeners();
  }

  Future<void> setTimerCountdownSeconds(int value) async {
    await _preferences.setInt(_timerCountdownKey, value);
    notifyListeners();
  }

  Future<void> setRecordProof(bool value) async {
    await _preferences.setBool(_recordProofKey, value);
    notifyListeners();
  }

  Future<void> setShowStats(bool value) async {
    await _preferences.setBool(_showStatsKey, value);
    notifyListeners();
  }

  Future<void> setShowQualifiers(bool value) async {
    await _preferences.setBool(_showQualifiersKey, value);
    notifyListeners();
  }

  Future<void> _setString(String key, String value) async {
    await _preferences.setString(key, value);
    notifyListeners();
  }
}
