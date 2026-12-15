import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/search_history_entry.dart';

class HistoryService {
  static const String _storageKey = 'whereami_search_history_v1';
  static const int _maxEntries = 100;

  Future<List<SearchHistoryEntry>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final entries = list
          .whereType<Map<String, dynamic>>()
          .map(SearchHistoryEntry.fromJson)
          .toList();
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return entries;
    } catch (_) {
      return [];
    }
  }

  Future<List<SearchHistoryEntry>> addEntry(SearchHistoryEntry entry) async {
    final current = await loadHistory();
    final updated = [entry, ...current];
    if (updated.length > _maxEntries) {
      updated.removeRange(_maxEntries, updated.length);
    }
    await _save(updated);
    return updated;
  }

  Future<List<SearchHistoryEntry>> deleteEntry(String id) async {
    final current = await loadHistory();
    final updated = current.where((e) => e.id != id).toList();
    await _save(updated);
    return updated;
  }

  Future<List<SearchHistoryEntry>> deleteEntries(Set<String> ids) async {
    final current = await loadHistory();
    final updated = current.where((e) => !ids.contains(e.id)).toList();
    await _save(updated);
    return updated;
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _save(List<SearchHistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(entries.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }
}
