import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class QuranWordItem {
  final String text;
  final String verseKey;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final int juz;
  final bool isEnd;

  QuranWordItem({
    required this.text,
    required this.verseKey,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.juz,
    required this.isEnd,
  });

  Map<String, dynamic> toJson() => {
        't': text,
        'v': verseKey,
        'sn': surahNumber,
        'sname': surahName,
        'an': ayahNumber,
        'j': juz,
        'e': isEnd,
      };

  factory QuranWordItem.fromJson(Map<String, dynamic> j) => QuranWordItem(
        text: j['t'] ?? '',
        verseKey: j['v'] ?? '1:1',
        surahNumber: j['sn'] ?? 1,
        surahName: j['sname'] ?? '',
        ayahNumber: j['an'] ?? 1,
        juz: j['j'] ?? 1,
        isEnd: j['e'] ?? false,
      );
}

class MistakeRecord {
  final String verseKey;
  final String surahName;
  final int ayahNumber;
  final String missedWord;
  final int page;
  int count;

  MistakeRecord({
    required this.verseKey,
    required this.surahName,
    required this.ayahNumber,
    required this.missedWord,
    required this.page,
    this.count = 1,
  });

  Map<String, dynamic> toJson() => {
        'v': verseKey,
        's': surahName,
        'a': ayahNumber,
        'w': missedWord,
        'p': page,
        'c': count,
      };

  factory MistakeRecord.fromJson(Map<String, dynamic> j) => MistakeRecord(
        verseKey: j['v'] ?? '1:1',
        surahName: j['s'] ?? '',
        ayahNumber: j['a'] ?? 1,
        missedWord: j['w'] ?? '',
        page: j['p'] ?? 1,
        count: j['c'] ?? 1,
      );
}

class AppStorage {
  static Future<void> saveBookmark(int page, String verseKey, String surahName) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('bookmark_page', page);
    await p.setString('bookmark_verse', verseKey);
    await p.setString('bookmark_surah', surahName);
  }

  static Future<Map<String, dynamic>> getBookmark() async {
    final p = await SharedPreferences.getInstance();
    return {
      'page': p.getInt('bookmark_page') ?? 1,
      'verse': p.getString('bookmark_verse') ?? '1:1',
      'surah': p.getString('bookmark_surah') ?? 'سورة الفاتحة',
    };
  }

  static Future<void> setTajweedEnabled(bool enabled) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('tajweed_enabled', enabled);
  }

  static Future<bool> getTajweedEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('tajweed_enabled') ?? true;
  }

  static Future<void> recordMistake(MistakeRecord item) async {
    final p = await SharedPreferences.getInstance();
    final list = await getMistakes();
    final idx = list.indexWhere((e) => e.verseKey == item.verseKey && e.missedWord == item.missedWord);
    if (idx >= 0) {
      list[idx].count += 1;
    } else {
      list.add(item);
    }
    await p.setString('mistakes_list', jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  static Future<List<MistakeRecord>> getMistakes() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('mistakes_list');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => MistakeRecord.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<void> clearMistake(String verseKey, String word) async {
    final p = await SharedPreferences.getInstance();
    final list = await getMistakes();
    list.removeWhere((e) => e.verseKey == verseKey && e.missedWord == word);
    await p.setString('mistakes_list', jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  static Future<void> updateDailyStats({required int correctWords, required int totalAttempted}) async {
    final p = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final savedDate = p.getString('stats_date') ?? '';
    int cWords = (savedDate == today) ? (p.getInt('today_correct') ?? 0) : 0;
    int tWords = (savedDate == today) ? (p.getInt('today_total') ?? 0) : 0;

    cWords += correctWords;
    tWords += totalAttempted;

    await p.setString('stats_date', today);
    await p.setInt('today_correct', cWords);
    await p.setInt('today_total', tWords);

    final lastStreakDate = p.getString('last_streak_date') ?? '';
    int streak = p.getInt('streak_days') ?? 0;
    if (lastStreakDate != today && totalAttempted > 0) {
      streak += 1;
      await p.setInt('streak_days', streak);
      await p.setString('last_streak_date', today);
    }
  }

  static Future<Map<String, dynamic>> getDailyStats() async {
    final p = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final savedDate = p.getString('stats_date') ?? '';
    final cWords = (savedDate == today) ? (p.getInt('today_correct') ?? 0) : 0;
    final tWords = (savedDate == today) ? (p.getInt('today_total') ?? 0) : 0;
    final accuracy = tWords > 0 ? ((cWords / tWords) * 100).clamp(0, 100).round() : 100;

    return {
      'correct': cWords,
      'total': tWords,
      'accuracy': accuracy,
      'streak': p.getInt('streak_days') ?? 0,
      'hifzGoalPages': p.getInt('goal_hifz_pages') ?? 1,
      'reviewGoalPages': p.getInt('goal_review_pages') ?? 5,
      'completedHifz': (savedDate == today) ? (p.getInt('done_hifz') ?? 0) : 0,
      'completedReview': (savedDate == today) ? (p.getInt('done_review') ?? 0) : 0,
    };
  }
}
