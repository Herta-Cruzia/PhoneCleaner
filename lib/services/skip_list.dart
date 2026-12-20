import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';

/// What the user decided about one item. Saved on the device, so cleaning can
/// carry on across sessions.
enum Mark {
  /// Never touched by any scan. Hidden for good until the user clears it.
  essential,

  /// Looked at and fine as it is. Hidden so it is not reviewed again.
  safe,

  /// Picked for deletion, but not deleted yet.
  selected,
}

class SkipList extends ChangeNotifier {
  SkipList._(this._prefs, this._entries);

  /// For tests and pages built without app setup. Not saved.
  SkipList.memory() : _prefs = null, _entries = {};

  final SharedPreferences? _prefs;
  final Map<String, _Entry> _entries;

  static SkipList instance = SkipList.memory();

  static Future<SkipList> load() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, _Entry>{};
    // Older versions saved only "id<TAB>size" and meant essential.
    for (final line in prefs.getStringList('skipList') ?? const <String>[]) {
      final cut = line.lastIndexOf('\t');
      if (cut <= 0) continue;
      map[line.substring(0, cut)] = _Entry(
        Mark.essential,
        int.tryParse(line.substring(cut + 1)) ?? 0,
      );
    }
    for (final line in prefs.getStringList('reviewState') ?? const <String>[]) {
      final parts = line.split('\t');
      if (parts.length < 3) continue;
      final mark = Mark.values.where((m) => m.name == parts[parts.length - 2]);
      if (mark.isEmpty) continue;
      final id = parts.sublist(0, parts.length - 2).join('\t');
      map[id] = _Entry(mark.first, int.tryParse(parts.last) ?? 0);
    }
    return instance = SkipList._(prefs, map);
  }

  Mark? statusOf(String id) => _entries[id]?.mark;
  bool contains(String id) => _entries.containsKey(id);

  int countOf(Mark m) => _entries.values.where((e) => e.mark == m).length;
  int bytesOf(Mark m) =>
      _entries.values.where((e) => e.mark == m).fold(0, (a, e) => a + e.size);

  /// Essential items. Kept for the Settings screen.
  int get count => countOf(Mark.essential);
  int get bytes => bytesOf(Mark.essential);

  /// Removes essential and safe items. Selected ones stay so they can be
  /// picked up where the user left off.
  List<CleanItem> hide(List<CleanItem> items) => items.where((i) {
    final m = statusOf(i.id);
    return m != Mark.essential && m != Mark.safe;
  }).toList();

  /// Items not yet looked at: no mark of any kind.
  List<CleanItem> unreviewed(List<CleanItem> items) =>
      items.where((i) => !contains(i.id)).toList();

  List<CleanItem> selectedOf(List<CleanItem> items) =>
      items.where((i) => statusOf(i.id) == Mark.selected).toList();

  Future<void> set(Iterable<CleanItem> items, Mark mark) async {
    for (final i in items) {
      _entries[i.id] = _Entry(mark, i.size);
    }
    await _save();
  }

  /// Same as [set] with [Mark.essential].
  Future<void> add(Iterable<CleanItem> items) => set(items, Mark.essential);

  Future<void> unmark(Iterable<String> ids) async {
    for (final id in ids) {
      _entries.remove(id);
    }
    await _save();
  }

  Future<void> clearMark(Mark m) async {
    _entries.removeWhere((_, e) => e.mark == m);
    await _save();
  }

  Future<void> clear() => clearMark(Mark.essential);

  Future<void> _save() async {
    await _prefs?.setStringList('reviewState', [
      for (final e in _entries.entries)
        '${e.key}\t${e.value.mark.name}\t${e.value.size}',
    ]);
    await _prefs?.remove('skipList');
    notifyListeners();
  }
}

class _Entry {
  const _Entry(this.mark, this.size);
  final Mark mark;
  final int size;
}
