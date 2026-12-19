import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';

/// Things the user chose to keep. They are hidden from scan results so they
/// never come back. Stored on the device only.
class SkipList extends ChangeNotifier {
  SkipList._(this._prefs, this._entries);

  /// For tests and pages built without app setup. Not saved.
  SkipList.memory() : _prefs = null, _entries = {};

  final SharedPreferences? _prefs;
  final Map<String, int> _entries; // id -> size in bytes

  static SkipList instance = SkipList.memory();

  static Future<SkipList> load() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, int>{};
    for (final line in prefs.getStringList('skipList') ?? const <String>[]) {
      final cut = line.lastIndexOf('\t');
      if (cut <= 0) continue;
      map[line.substring(0, cut)] = int.tryParse(line.substring(cut + 1)) ?? 0;
    }
    return instance = SkipList._(prefs, map);
  }

  int get count => _entries.length;
  int get bytes => _entries.values.fold(0, (a, b) => a + b);
  bool contains(String id) => _entries.containsKey(id);

  List<CleanItem> hide(List<CleanItem> items) =>
      items.where((i) => !contains(i.id)).toList();

  Future<void> add(Iterable<CleanItem> items) async {
    for (final i in items) {
      _entries[i.id] = i.size;
    }
    await _save();
  }

  Future<void> clear() async {
    _entries.clear();
    await _save();
  }

  Future<void> _save() async {
    await _prefs?.setStringList('skipList', [
      for (final e in _entries.entries) '${e.key}\t${e.value}',
    ]);
    notifyListeners();
  }
}
