import 'package:shared_preferences/shared_preferences.dart';

// The last things a resident searched for, newest first. When the list is full the oldest one is dropped.
class RecentSearches {
  static const maxItems = 8;
  final String key;
  const RecentSearches(this.key);

  Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(key) ?? [];
    } catch (_) {
      return [];
    }
  }

  // Puts [term] first (no duplicates) and cuts the list to [maxItems]
  Future<List<String>> add(String term) async {
    final t = term.trim();
    if (t.isEmpty) return load();
    final list = await load();
    list.removeWhere((x) => x.toLowerCase() == t.toLowerCase());
    list.insert(0, t);
    if (list.length > maxItems) list.removeRange(maxItems, list.length);
    return _save(list);
  }

  Future<List<String>> remove(String term) async {
    final list = await load();
    list.remove(term);
    return _save(list);
  }

  Future<List<String>> _save(List<String> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(key, list);
    } catch (_) {}
    return list;
  }
}
