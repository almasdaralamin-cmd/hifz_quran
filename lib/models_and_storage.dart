import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class QuranWordItem {
  final String text;
  final String tajweedRaw;
  final String wordMeaning;
  final String verseKey;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final int juz;
  final int lineNumber;
  final bool isEnd;

  QuranWordItem({
    required this.text,
    this.tajweedRaw = '',
    this.wordMeaning = '',
    required this.verseKey,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.juz,
    this.lineNumber = 1,
    required this.isEnd,
  });

  Map<String, dynamic> toJson() => {
        't': text,
        'tj': tajweedRaw,
        'wm': wordMeaning,
        'v': verseKey,
        'sn': surahNumber,
        'sname': surahName,
        'an': ayahNumber,
        'j': juz,
        'ln': lineNumber,
        'e': isEnd,
      };

  factory QuranWordItem.fromJson(Map<String, dynamic> j) => QuranWordItem(
        text: j['t'] ?? '',
        tajweedRaw: j['tj'] ?? '',
        wordMeaning: j['wm'] ?? '',
        verseKey: j['v'] ?? '1:1',
        surahNumber: j['sn'] ?? 1,
        surahName: j['sname'] ?? '',
        ayahNumber: j['an'] ?? 1,
        juz: j['j'] ?? 1,
        lineNumber: j['ln'] ?? 1,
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

class QuranIndexData {
  static const List<Map<String, dynamic>> surahs = [
    {'n': 1, 'name': 'الفاتحة', 'page': 1},
    {'n': 2, 'name': 'البقرة', 'page': 2},
    {'n': 3, 'name': 'آل عمران', 'page': 50},
    {'n': 4, 'name': 'النساء', 'page': 77},
    {'n': 5, 'name': 'المائدة', 'page': 106},
    {'n': 6, 'name': 'الأنعام', 'page': 128},
    {'n': 7, 'name': 'الأعراف', 'page': 151},
    {'n': 8, 'name': 'الأنفال', 'page': 177},
    {'n': 9, 'name': 'التوبة', 'page': 187},
    {'n': 10, 'name': 'يونس', 'page': 208},
    {'n': 11, 'name': 'هود', 'page': 221},
    {'n': 12, 'name': 'يوسف', 'page': 235},
    {'n': 13, 'name': 'الرعد', 'page': 249},
    {'n': 14, 'name': 'إبراهيم', 'page': 255},
    {'n': 15, 'name': 'الحجر', 'page': 262},
    {'n': 16, 'name': 'النحل', 'page': 267},
    {'n': 17, 'name': 'الإسراء', 'page': 282},
    {'n': 18, 'name': 'الكهف', 'page': 293},
    {'n': 19, 'name': 'مريم', 'page': 305},
    {'n': 20, 'name': 'طه', 'page': 312},
    {'n': 21, 'name': 'الأنبياء', 'page': 322},
    {'n': 22, 'name': 'الحج', 'page': 332},
    {'n': 23, 'name': 'المؤمنون', 'page': 342},
    {'n': 24, 'name': 'النور', 'page': 350},
    {'n': 25, 'name': 'الفرقان', 'page': 359},
    {'n': 26, 'name': 'الشعراء', 'page': 367},
    {'n': 27, 'name': 'النمل', 'page': 377},
    {'n': 28, 'name': 'القصص', 'page': 385},
    {'n': 29, 'name': 'العنكبوت', 'page': 396},
    {'n': 30, 'name': 'الروم', 'page': 404},
    {'n': 31, 'name': 'لقمان', 'page': 411},
    {'n': 32, 'name': 'السجدة', 'page': 415},
    {'n': 33, 'name': 'الأحزاب', 'page': 418},
    {'n': 34, 'name': 'سبأ', 'page': 428},
    {'n': 35, 'name': 'فاطر', 'page': 434},
    {'n': 36, 'name': 'يس', 'page': 440},
    {'n': 37, 'name': 'الصافات', 'page': 446},
    {'n': 38, 'name': 'ص', 'page': 453},
    {'n': 39, 'name': 'الزمر', 'page': 458},
    {'n': 40, 'name': 'غافر', 'page': 467},
    {'n': 41, 'name': 'فصلت', 'page': 477},
    {'n': 42, 'name': 'الشورى', 'page': 483},
    {'n': 43, 'name': 'الزخرف', 'page': 489},
    {'n': 44, 'name': 'الدخان', 'page': 496},
    {'n': 45, 'name': 'الجاثية', 'page': 499},
    {'n': 46, 'name': 'الأحقاف', 'page': 502},
    {'n': 47, 'name': 'محمد', 'page': 507},
    {'n': 48, 'name': 'الفتح', 'page': 511},
    {'n': 49, 'name': 'الحجرات', 'page': 515},
    {'n': 50, 'name': 'ق', 'page': 518},
    {'n': 51, 'name': 'الذاريات', 'page': 520},
    {'n': 52, 'name': 'الطور', 'page': 523},
    {'n': 53, 'name': 'النجم', 'page': 526},
    {'n': 54, 'name': 'القمر', 'page': 528},
    {'n': 55, 'name': 'الرحمن', 'page': 531},
    {'n': 56, 'name': 'الواقعة', 'page': 534},
    {'n': 57, 'name': 'الحديد', 'page': 537},
    {'n': 58, 'name': 'المجادلة', 'page': 542},
    {'n': 59, 'name': 'الحشر', 'page': 545},
    {'n': 60, 'name': 'الممتحنة', 'page': 549},
    {'n': 61, 'name': 'الصف', 'page': 551},
    {'n': 62, 'name': 'الجمعة', 'page': 553},
    {'n': 63, 'name': 'المنافقون', 'page': 554},
    {'n': 64, 'name': 'التغابن', 'page': 556},
    {'n': 65, 'name': 'الطلاق', 'page': 558},
    {'n': 66, 'name': 'التحريم', 'page': 560},
    {'n': 67, 'name': 'الملك', 'page': 562},
    {'n': 68, 'name': 'القلم', 'page': 564},
    {'n': 69, 'name': 'الحاقة', 'page': 566},
    {'n': 70, 'name': 'المعارج', 'page': 568},
    {'n': 71, 'name': 'نوح', 'page': 570},
    {'n': 72, 'name': 'الجن', 'page': 572},
    {'n': 73, 'name': 'المزمل', 'page': 574},
    {'n': 74, 'name': 'المدثر', 'page': 575},
    {'n': 75, 'name': 'القيامة', 'page': 577},
    {'n': 76, 'name': 'الإنسان', 'page': 578},
    {'n': 77, 'name': 'المرسلات', 'page': 580},
    {'n': 78, 'name': 'النبأ', 'page': 582},
    {'n': 79, 'name': 'النازعات', 'page': 583},
    {'n': 80, 'name': 'عبس', 'page': 585},
    {'n': 81, 'name': 'التكوير', 'page': 586},
    {'n': 82, 'name': 'الانفطار', 'page': 587},
    {'n': 83, 'name': 'المطففين', 'page': 587},
    {'n': 84, 'name': 'الانشقاق', 'page': 589},
    {'n': 85, 'name': 'البروج', 'page': 590},
    {'n': 86, 'name': 'الطارق', 'page': 591},
    {'n': 87, 'name': 'الأعلى', 'page': 591},
    {'n': 88, 'name': 'الغاشية', 'page': 592},
    {'n': 89, 'name': 'الفجر', 'page': 593},
    {'n': 90, 'name': 'البلد', 'page': 594},
    {'n': 91, 'name': 'الشمس', 'page': 595},
    {'n': 92, 'name': 'الليل', 'page': 595},
    {'n': 93, 'name': 'الضحى', 'page': 596},
    {'n': 94, 'name': 'الشرح', 'page': 596},
    {'n': 95, 'name': 'التين', 'page': 597},
    {'n': 96, 'name': 'العلق', 'page': 597},
    {'n': 97, 'name': 'القدر', 'page': 598},
    {'n': 98, 'name': 'البينة', 'page': 598},
    {'n': 99, 'name': 'الزلزلة', 'page': 599},
    {'n': 100, 'name': 'العاديات', 'page': 599},
    {'n': 101, 'name': 'القارعة', 'page': 600},
    {'n': 102, 'name': 'التكاثر', 'page': 600},
    {'n': 103, 'name': 'العصر', 'page': 601},
    {'n': 104, 'name': 'الهمزة', 'page': 601},
    {'n': 105, 'name': 'الفيل', 'page': 601},
    {'n': 106, 'name': 'قريش', 'page': 602},
    {'n': 107, 'name': 'الماعون', 'page': 602},
    {'n': 108, 'name': 'الكوثر', 'page': 602},
    {'n': 109, 'name': 'الكافرون', 'page': 603},
    {'n': 110, 'name': 'النصر', 'page': 603},
    {'n': 111, 'name': 'المسد', 'page': 603},
    {'n': 112, 'name': 'الإخلاص', 'page': 604},
    {'n': 113, 'name': 'الفلق', 'page': 604},
    {'n': 114, 'name': 'الناس', 'page': 604},
  ];

  static const List<int> juzStartPages = [
    1, 22, 42, 62, 82, 102, 121, 142, 162, 182,
    201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
    402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
  ];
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
