import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wodreplog/data/settings_controller.dart';
import 'package:wodreplog/domain/strength_tools.dart';

void main() {
  Future<(SettingsController, SharedPreferences)> create([
    Map<String, Object> values = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    final preferences = await SharedPreferences.getInstance();
    return (SettingsController(preferences), preferences);
  }

  test('defaults', () async {
    final (settings, _) = await create();
    expect(settings.athleteName, '');
    expect(settings.languageCode, isNull);
    expect(settings.weightUnit, WeightUnit.kg);
    expect(settings.eventName, '');
    expect(settings.recordingCountdownSeconds, 10);
    expect(settings.timerCountdownSeconds, 3);
    expect(settings.recordProof, isFalse);
    expect(settings.showStats, isFalse, reason: 'Stats are opt-in');
    expect(settings.showQualifiers, isTrue);
  });

  test('reads the athlete name written by older versions', () async {
    final (legacy, _) = await create({'recorderAthleteName': 'Sam'});
    expect(legacy.athleteName, 'Sam');

    final (both, _) = await create({
      'recorderAthleteName': 'Old',
      'athleteName': 'New',
    });
    expect(both.athleteName, 'New');
  });

  test('an unknown weight unit falls back to kg', () async {
    final (settings, _) = await create({'weightUnit': 'stone'});
    expect(settings.weightUnit, WeightUnit.kg);
  });

  test('setters persist, trim text and notify listeners', () async {
    final (settings, preferences) = await create();
    var notifications = 0;
    settings.addListener(() => notifications++);

    await settings.setAthleteName('  Sam Briggs ');
    await settings.setEventName(' Open 2026  ');
    await settings.setWeightUnit(WeightUnit.lb);
    await settings.setRecordingCountdownSeconds(15);
    await settings.setTimerCountdownSeconds(0);
    await settings.setRecordProof(true);
    await settings.setShowStats(true);
    await settings.setShowQualifiers(false);
    await settings.setLanguageCode('de');

    expect(notifications, 9);
    expect(settings.athleteName, 'Sam Briggs');
    expect(settings.eventName, 'Open 2026');
    expect(settings.weightUnit, WeightUnit.lb);
    expect(settings.recordingCountdownSeconds, 15);
    expect(settings.timerCountdownSeconds, 0);
    expect(settings.recordProof, isTrue);
    expect(settings.showStats, isTrue);
    expect(settings.showQualifiers, isFalse);
    expect(settings.languageCode, 'de');

    // Stored under stable keys, so a new controller sees the same values.
    final reloaded = SettingsController(preferences);
    expect(reloaded.athleteName, 'Sam Briggs');
    expect(reloaded.weightUnit, WeightUnit.lb);
    expect(preferences.getString('weightUnit'), 'lb');
  });

  test('clearing the language follows the system again', () async {
    final (settings, preferences) = await create({'languageCode': 'de'});
    await settings.setLanguageCode(null);
    expect(settings.languageCode, isNull);
    expect(preferences.containsKey('languageCode'), isFalse);
  });
}
