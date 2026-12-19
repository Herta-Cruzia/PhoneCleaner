import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

class Settings extends ChangeNotifier {
  Settings._(this._prefs);

  final SharedPreferences _prefs;

  static Future<Settings> load() async =>
      Settings._(await SharedPreferences.getInstance());

  ThemeMode get themeMode =>
      ThemeMode.values[(_prefs.getInt('theme') ?? 0).clamp(0, 2)];
  bool get weeklyReminder => _prefs.getBool('reminder') ?? false;
  int get largeFileMb => _prefs.getInt('largeMb') ?? 100;
  int get unusedDays => _prefs.getInt('unusedDays') ?? 90;

  Future<void> setThemeMode(ThemeMode m) async {
    await _prefs.setInt('theme', m.index);
    notifyListeners();
  }

  Future<void> setWeeklyReminder(bool v) async {
    await _prefs.setBool('reminder', v);
    notifyListeners();
  }

  Future<void> setLargeFileMb(int v) async {
    await _prefs.setInt('largeMb', v);
    notifyListeners();
  }

  Future<void> setUnusedDays(int v) async {
    await _prefs.setInt('unusedDays', v);
    notifyListeners();
  }
}
