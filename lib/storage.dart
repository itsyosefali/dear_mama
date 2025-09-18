import 'package:shared_preferences/shared_preferences.dart';

class MessageStorage {
  static const _kMessages = 'messages_list';
  static const _kActiveIndex = 'messages_active_index';
  // Native Android service reads this cached value to show popup from background
  static const _kActiveMessageCache = 'mama_active_message_text';
  static const _kActiveDaysMask = 'mama_active_days_mask'; // 7-bit mask Mon=1..Sun=7
  static const _kActiveSelectedLines = 'mama_active_selected_lines'; // CSV of zero-based indexes

  Future<List<String>> getMessages() async {
    final prefs = await SharedPreferences.getInstance();
    return List<String>.from(prefs.getStringList(_kMessages) ?? const []);
  }

  Future<void> setMessages(List<String> messages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kMessages, messages);
  await _refreshActiveMessageCache(prefs: prefs);
  }

  Future<int?> getActiveIndex() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getInt(_kActiveIndex);
    if (v == null || v < 0) return null;
    return v;
  }

  Future<void> setActiveIndex(int? index) async {
    final prefs = await SharedPreferences.getInstance();
    if (index == null) {
      await prefs.remove(_kActiveIndex);
    } else {
      await prefs.setInt(_kActiveIndex, index);
    }
  await _refreshActiveMessageCache(prefs: prefs);
  }

  Future<void> addMessage(String text) async {
    final list = await getMessages();
    list.add(text);
    await setMessages(list);
  // setMessages already refreshes the cache
  }

  Future<void> updateMessage(int index, String text) async {
    final list = await getMessages();
    if (index < 0 || index >= list.length) return;
    list[index] = text;
    await setMessages(list);
  // setMessages already refreshes the cache
  }

  Future<void> deleteMessage(int index) async {
    final list = await getMessages();
    if (index < 0 || index >= list.length) return;
    list.removeAt(index);
    await setMessages(list);
    final currentActive = await getActiveIndex();
    if (currentActive == null) return;
    if (currentActive == index) {
      await setActiveIndex(null);
    } else if (currentActive > index) {
      await setActiveIndex(currentActive - 1);
    }
  }

  // Days selection: 1=Mon .. 7=Sun
  Future<Set<int>> getActiveDays() async {
    final prefs = await SharedPreferences.getInstance();
  final has = prefs.containsKey(_kActiveDaysMask);
  final mask = prefs.getInt(_kActiveDaysMask);
  if (!has || mask == null) {
      // Default: all days enabled
      return {1,2,3,4,5,6,7};
    }
    final set = <int>{};
    for (var d = 1; d <= 7; d++) {
      final bit = 1 << (d - 1);
      if ((mask & bit) != 0) set.add(d);
    }
  // If mask stored but empty => no days selected
    return set;
  }

  Future<void> setActiveDays(Set<int> days) async {
    int mask = 0;
    for (final d in days) {
      if (d >= 1 && d <= 7) mask |= (1 << (d - 1));
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kActiveDaysMask, mask);
  await _refreshActiveMessageCache(prefs: prefs);
  }

  // Selected lines for the active message. Empty => all lines
  Future<Set<int>> getActiveSelectedLines() async {
    final prefs = await SharedPreferences.getInstance();
    final csv = prefs.getString(_kActiveSelectedLines);
    if (csv == null || csv.trim().isEmpty) return <int>{};
    final parts = csv.split(',');
    final set = <int>{};
    for (final p in parts) {
      final v = int.tryParse(p.trim());
      if (v != null && v >= 0) set.add(v);
    }
    return set;
  }

  Future<void> setActiveSelectedLines(Set<int> lines) async {
    final prefs = await SharedPreferences.getInstance();
    if (lines.isEmpty) {
      await prefs.remove(_kActiveSelectedLines);
    } else {
  final list = lines.toList()..sort();
  await prefs.setString(_kActiveSelectedLines, list.join(','));
    }
  await _refreshActiveMessageCache(prefs: prefs);
  }

  // Helper used by UI to compute the popup text from current selections.
  Future<String?> computePopupText() async {
    final messages = await getMessages();
    final idx = await getActiveIndex();
    if (idx == null || idx < 0 || idx >= messages.length) return null;
    final full = messages[idx].trim();
    if (full.isEmpty) return null;
    final days = await getActiveDays();
    final today = _todayMon1Sun7();
    if (!days.contains(today)) return null;
    final selected = await getActiveSelectedLines();
    if (selected.isEmpty) return full; // all lines
    final lines = full.split('\n');
    final filtered = <String>[];
    for (final i in selected.toList()..sort()) {
      if (i >= 0 && i < lines.length) {
        final t = lines[i].trim();
        if (t.isNotEmpty) filtered.add(t);
      }
    }
    if (filtered.isEmpty) return null;
    return filtered.join('\n');
  }

  int _todayMon1Sun7() {
    final w = DateTime.now().weekday; // Mon=1..Sun=7 in Dart
    return w;
  }

  // Keep a plain-text cache of the currently active message so the
  // Android foreground service can read it without spinning up Flutter.
  Future<void> _refreshActiveMessageCache({SharedPreferences? prefs}) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final messages = List<String>.from(p.getStringList(_kMessages) ?? const []);
    final idx = p.getInt(_kActiveIndex);
    final hasActive = idx != null && idx >= 0 && idx < messages.length;
    if (hasActive) {
      final text = messages[idx].trim();
      if (text.isNotEmpty) {
        // Respect selected lines when caching
        final csv = p.getString(_kActiveSelectedLines);
        String finalText = text;
        if (csv != null && csv.trim().isNotEmpty) {
          final lines = text.split('\n');
          final indices = csv
              .split(',')
              .map((e) => int.tryParse(e.trim()))
              .whereType<int>()
              .toList()
            ..sort();
          final filtered = <String>[];
          for (final i in indices) {
            if (i >= 0 && i < lines.length) {
              final t = lines[i].trim();
              if (t.isNotEmpty) filtered.add(t);
            }
          }
          if (filtered.isNotEmpty) {
            finalText = filtered.join('\n');
          }
        }
        await p.setString(_kActiveMessageCache, finalText);
        return;
      }
    }
    await p.remove(_kActiveMessageCache);
  }
}
