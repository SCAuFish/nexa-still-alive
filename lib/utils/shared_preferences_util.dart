import 'package:shared_preferences/shared_preferences.dart';

enum SharedPreferencesKeys {
  systemPrompt,
  roleType,
  message,
  timestamp,
  state,
  totalDays,
}

class SharedPreferencesUtil {
  static Future<SharedPreferences> getInstance() async {
    return await SharedPreferences.getInstance();
  }

  static Future<void> setString(SharedPreferencesKeys key, String value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString(key.toString(), value);
  }

  static Future<String?> getString(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(key.toString());
  }

  static Future<void> remove(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.remove(key.toString());
  }

  static Future<void> clear() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.clear();
  }

  static Future<void> setBool(SharedPreferencesKeys key, bool value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool(key.toString(), value);
  }

  static Future<bool?>? getBool(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key.toString());
  }

  static Future<void> setInt(SharedPreferencesKeys key, int value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setInt(key.toString(), value);
  }

  static Future<int?>? getInt(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getInt(key.toString());
  }

  static Future<void> setDouble(SharedPreferencesKeys key, double value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setDouble(key.toString(), value);
  }

  static Future<double?>? getDouble(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(key.toString());
  }

  static Future<void> setStringList(
    SharedPreferencesKeys key,
    List<String> value,
  ) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setStringList(key.toString(), value);
  }

  static Future<List<String>?>? getStringList(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(key.toString());
  }

  static Future<void> setDynamic(
    SharedPreferencesKeys key,
    dynamic value,
  ) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool(key.toString(), value);
  }

  static Future<bool?>? getDynamic(SharedPreferencesKeys key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key.toString());
  }
}
