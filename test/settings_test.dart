import 'package:flutter_test/flutter_test.dart';
import 'package:iona/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('settings are restored from storage and changes are saved', () async {
    SharedPreferences.setMockInitialValues({
      'settings.user_name': 'Saved Name',
      'settings.units': 'oz',
      'settings.sound': false,
      'settings.reminder_minutes': 555,
      'settings.health_info': '{"age":"30"}',
    });

    await initAppSettings();

    expect(settingsUserName.value, 'Saved Name');
    expect(appUnits.value, 'oz');
    expect(prefSound.value, isFalse);
    expect(reminderTime.value.hour, 9);
    expect(reminderTime.value.minute, 15);
    expect(healthInfo.value['age'], '30');

    appLang.value = 'English';
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.lang'), 'English');
  });
}
