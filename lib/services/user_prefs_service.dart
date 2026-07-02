import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

enum ReadingStatus {
  unread,
  reading,
  completed,
}

class UserPrefsService {
  static const String _bookmarkKeyPrefix = 'bookmark_';
  static const String _customBookmarksKeyPrefix = 'custom_bookmarks_';
  static const String _favoritesKey = 'favorites_list';
  static const String _statusKeyPrefix = 'status_';

  // --- Custom Bookmarks ---
  static Future<List<Map<String, String>>> getCustomBookmarks(String ebookId) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? bookmarksJson = prefs.getStringList('$_customBookmarksKeyPrefix$ebookId');
    if (bookmarksJson == null) return [];
    
    return bookmarksJson.map((jsonStr) {
      try {
        final Map<String, dynamic> map = jsonDecode(jsonStr);
        return map.map((key, value) => MapEntry(key, value.toString()));
      } catch (e) {
        return <String, String>{};
      }
    }).toList();
  }

  static Future<void> saveCustomBookmark(String ebookId, String label, String position) async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, String>> currentBookmarks = await getCustomBookmarks(ebookId);
    
    currentBookmarks.add({
      'label': label,
      'position': position,
      'timestamp': DateTime.now().toIso8601String(),
    });
    
    final List<String> jsonList = currentBookmarks.map((map) => jsonEncode(map)).toList();
    await prefs.setStringList('$_customBookmarksKeyPrefix$ebookId', jsonList);
  }

  static Future<void> deleteCustomBookmark(String ebookId, String position) async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, String>> currentBookmarks = await getCustomBookmarks(ebookId);
    
    currentBookmarks.removeWhere((b) => b['position'] == position);
    
    final List<String> jsonList = currentBookmarks.map((map) => jsonEncode(map)).toList();
    await prefs.setStringList('$_customBookmarksKeyPrefix$ebookId', jsonList);
  }

  // --- Auto-Saved Reading Progress ---
  static Future<void> saveBookmark(String ebookId, String position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_bookmarkKeyPrefix$ebookId', position);
    
    // Auto-mark as reading when a bookmark is saved (if not already completed)
    final currentStatus = await getReadingStatus(ebookId);
    if (currentStatus != ReadingStatus.completed) {
      await setReadingStatus(ebookId, ReadingStatus.reading);
    }
  }

  static Future<String?> getBookmark(String ebookId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_bookmarkKeyPrefix$ebookId');
  }

  // --- Favorites ---
  static Future<List<String>> getFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritesKey) ?? [];
  }

  static Future<void> toggleFavorite(String ebookId) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> favs = prefs.getStringList(_favoritesKey) ?? [];
    if (favs.contains(ebookId)) {
      favs.remove(ebookId);
    } else {
      favs.add(ebookId);
    }
    await prefs.setStringList(_favoritesKey, favs);
  }

  static Future<bool> isFavorite(String ebookId) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> favs = prefs.getStringList(_favoritesKey) ?? [];
    return favs.contains(ebookId);
  }

  // --- Reading Status ---
  static Future<void> setReadingStatus(String ebookId, ReadingStatus status) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_statusKeyPrefix$ebookId', status.index);
  }

  static Future<ReadingStatus> getReadingStatus(String ebookId) async {
    final prefs = await SharedPreferences.getInstance();
    int? index = prefs.getInt('$_statusKeyPrefix$ebookId');
    if (index == null) return ReadingStatus.unread;
    if (index < 0 || index >= ReadingStatus.values.length) return ReadingStatus.unread;
    return ReadingStatus.values[index];
  }
}
