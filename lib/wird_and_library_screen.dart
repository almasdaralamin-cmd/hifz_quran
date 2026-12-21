import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models_and_storage.dart';

class WirdAndMasteryScreen extends StatefulWidget {
  final Function(int) onJumpToPage;
  const WirdAndMasteryScreen({super.key, required this.onJumpToPage});

  @override
  State<WirdAndMasteryScreen> createState() => _WirdAndMasteryScreenState();
}

class _WirdAndMasteryScreenState extends State<WirdAndMasteryScreen> {
  Map<String, dynamic> _stats = {
    'accuracy': 100,
    'streak': 0,
    'hifzGoalPages': 1,
    'reviewGoalPages': 5,
    'completedHifz': 0,
    'completedReview': 0,
    'correct': 0,
    'total': 0,
  };

  @override
  void initState() {
    super.initState();
    _refreshStats();
  }

  Future<void> _refreshStats() async {
    final s = await AppStorage.getDailyStats();
    if (mounted) setState(() => _stats = s);
  }

  Future<void> _incrementProgress(String key) async {
    final p = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    await p.setString('stats_date', today);
    final current = p.getInt(key) ?? 0;
    await p.setInt(key, current + 1);
    await _refreshStats();
  }

  void _editGoalsDialog() {
    final hifzCtrl = TextEditingController(text: '${_stats['hifzGoalPages']}');
    final reviewCtrl = TextEditingController(text: '${_stats['reviewGoalPages']}');
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تخصيص أهداف الورد اليومي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: hifzCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'هدف الحفظ الجديد (صفحات يومياً)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reviewCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'هدف المراجعة اليومية (صفحات يومياً)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final h = int.tryParse(hifzCtrl.text) ?? 1;
              final r = int.tryParse(reviewCtrl.text) ?? 5;
              final p = await SharedPreferences.getInstance();
              await p.setInt('goal_hifz_pages', h.clamp(1, 50));
              await p.setInt('goal_review_pages', r.clamp(1, 100));
              if (mounted) {
                Navigator.pop(c);
                _refreshStats();
              }
            },
            child: const Text('حفظ الأهداف'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accuracy = _stats['accuracy'] as int;
    final streak = _stats['streak'] as int;
    final doneHifz = _stats['completedHifz'] as int;
    final goalHifz = _stats['hifzGoalPages'] as int;
    final doneReview = _stats['completedReview'] as int;
    final goalReview = _stats['reviewGoalPages'] as int;

    return Scaffold(
      appBar: AppBar(
        title: const Text('متابعة الورد ودرجة الإتقان اليومي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note),
            tooltip: 'تعديل أهداف الورد',
            onPressed: _editGoalsDialog,
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshStats),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStats,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 85,
                              height: 85,
                              child: CircularProgressIndicator(
                                value: accuracy / 100.0,
                                strokeWidth: 8,
                                backgroundColor: Colors.grey.withOpacity(0.2),
                                color: accuracy >= 85 ? Colors.green : Colors.orange,
                              ),
                            ),
                            Text('$accuracy%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text('درجة الإتقان اليومي', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Column(
                      children: [
                        const Icon(Icons.local_fire_department, color: Colors.deepOrange, size: 48),
                        Text('$streak يوم', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                        const Text('سلسلة الاستمرارية'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.auto_stories, color: Colors.teal, size: 32),
                title: const Text('ورد الحفظ الجديد اليومي', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المُنجز: $doneHifz من $goalHifz صفحة'),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: (doneHifz / goalHifz).clamp(0.0, 1.0)),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.add_circle, color: Colors.teal, size: 32),
                  onPressed: () => _incrementProgress('done_hifz'),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.repeat_on, color: Colors.indigo, size: 32),
                title: const Text('ورد المراجعة اليومي', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المُنجز: $doneReview من $goalReview صفحات'),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: (doneReview / goalReview).clamp(0.0, 1.0)),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.add_circle, color: Colors.indigo, size: 32),
                  onPressed: () => _incrementProgress('done_review'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LibraryAndBooksScreen extends StatefulWidget {
  final String currentEdition;
  final Function(String) onEditionSelected;

  const LibraryAndBooksScreen({
    super.key,
    required this.currentEdition,
    required this.onEditionSelected,
  });

  @override
  State<LibraryAndBooksScreen> createState() => _LibraryAndBooksScreenState();
}

class _LibraryAndBooksScreenState extends State<LibraryAndBooksScreen> {
  final List<Map<String, String>> _mushafEditions = [
    {'title': 'مصحف المدينة النبوية (حفص - الأساسي)', 'id': 'hafs_madinah_v3', 'api': 'quran-uthmani', 'isHafs': 'true', 'source': 'مجمع الملك فهد / Quran.com'},
    {'title': 'مصحف الأزهر الشريف (حفص)', 'id': 'hafs_azhar_v3', 'api': 'quran-uthmani', 'isHafs': 'true', 'source': 'مجمع الملك فهد / Quran.com'},
    {'title': 'مصحف حفص (إملائي مبسط)', 'id': 'hafs_simple_v3', 'api': 'quran-simple', 'isHafs': 'false', 'source': 'AlQuran Cloud'},
    {'title': 'مصحف قالون عن نافع (الأوقاف الليبية)', 'id': 'qaloon_ly_v3', 'api': 'ar.qaloon', 'isHafs': 'false', 'source': 'مجمع الملك فهد / AlQuran Cloud'},
    {'title': 'مصحف ورش عن نافع', 'id': 'warsh_v3', 'api': 'ar.warsh', 'isHafs': 'false', 'source': 'مجمع الملك فهد / AlQuran Cloud'},
    {'title': 'مصحف الدوري عن أبي عمرو', 'id': 'doori_v3', 'api': 'ar.doori', 'isHafs': 'false', 'source': 'مجمع الملك فهد / AlQuran Cloud'},
    {'title': 'مصحف السوسي عن أبي عمرو', 'id': 'soosi_v3', 'api': 'ar.soosi', 'isHafs': 'false', 'source': 'مجمع الملك فهد / AlQuran Cloud'},
    {'title': 'مصحف شعبة عن عاصم', 'id': 'shubah_v3', 'api': 'ar.shubah', 'isHafs': 'false', 'source': 'مجمع الملك فهد / AlQuran Cloud'},
  ];

  final List<Map<String, String>> _tafsirBooks = [
    {'title': 'التفسير الميسر (مجمع الملك فهد)', 'api': 'ar.muyassar'},
    {'title': 'تفسير الجلالين', 'api': 'ar.jalalayn'},
    {'title': 'تفسير ابن كثير (مختصر)', 'api': 'ar.ibnkathir'},
    {'title': 'تفسير السعدي (تيسير الكريم الرحمن)', 'api': 'ar.saadi'},
  ];

  final List<Map<String, String>> _myShamelaBooks = [
    {'title': 'البداية والنهاية - ابن كثير', 'url': 'https://shamela.ws/book/23708'},
    {'title': 'صحيح البخاري', 'url': 'https://shamela.ws/book/1681'},
    {'title': 'رياض الصالحين - النووي', 'url': 'https://shamela.ws/book/2348'},
  ];

  String? _downloadingTitle;
  int _downloadProgress = 0;
  int _downloadTotal = 604;
  final Set<String> _downloadedTafsirs = {};
  final TextEditingController _apiCtrl = TextEditingController();
  final TextEditingController _bookSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      _apiCtrl.text = p.getString('key') ?? '';
    });
    _checkDownloadedTafsirs();
  }

  Future<void> _checkDownloadedTafsirs() async {
    final dir = await getApplicationDocumentsDirectory();
    for (final t in _tafsirBooks) {
      final f = File('${dir.path}/tafsir_${t['api']}.json');
      if (await f.exists()) {
        _downloadedTafsirs.add(t['api']!);
      }
    }
    if (mounted) setState(() {});
  }

  String _toArabicDigits(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  Future<void> _downloadFullTafsirOffline(Map<String, String> tafsir) async {
    if (_downloadingTitle != null) return;
    final apiId = tafsir['api']!;
    setState(() {
      _downloadingTitle = tafsir['title'];
      _downloadProgress = 0;
      _downloadTotal = 114;
    });

    final dir = await getApplicationDocumentsDirectory();
    final outFile = File('${dir.path}/tafsir_$apiId.json');
    final Map<String, String> allAyahsTafsir = {};

    for (int s = 1; s <= 114; s++) {
      if (!mounted) break;
      try {
        final res = await http
            .get(Uri.parse('https://api.alquran.cloud/v1/surah/$s/$apiId'))
            .timeout(const Duration(seconds: 15));
        if (res.statusCode == 200) {
          final ayahs = jsonDecode(res.body)['data']['ayahs'] as List<dynamic>;
          for (final a in ayahs) {
            final key = '$s:${a['numberInSurah']}';
            allAyahsTafsir[key] = (a['text'] ?? '').toString();
          }
        }
      } catch (_) {}
      if (mounted) setState(() => _downloadProgress = s);
    }

    if (allAyahsTafsir.isNotEmpty) {
      await outFile.writeAsString(jsonEncode(allAyahsTafsir));
      _downloadedTafsirs.add(apiId);
    }

    if (mounted) {
      setState(() => _downloadingTitle = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحميل ${tafsir['title']} كاملاً (6236 آية) للعمل بدون إنترنت!')),
      );
    }
  }

  Future<void> _downloadMushafOffline(Map<String, String> ed) async {
    if (_downloadingTitle != null) return;
    setState(() {
      _downloadingTitle = ed['title'];
      _downloadProgress = 0;
      _downloadTotal = 604;
    });

    final dir = await getApplicationDocumentsDirectory();
    final isHafsUthmani = ed['isHafs'] == 'true';

    for (int p = 1; p <= 604; p++) {
      if (!mounted) break;
      final file = File('${dir.path}/wahy_${ed['id']}_p$p.json');
      if (!await file.exists()) {
        try {
          if (isHafsUthmani) {
            final quranComUrl = Uri.parse(
                'https://api.quran.com/api/v4/verses/by_page/$p?language=ar&word_translation_language=ar&words=true&word_fields=text_uthmani,line_number&translation_fields=text');
            final tajweedUrl = Uri.parse('https://api.alquran.cloud/v1/page/$p/quran-tajweed');

            final responses = await Future.wait([
              http.get(quranComUrl).timeout(const Duration(seconds: 15)),
              http.get(tajweedUrl).timeout(const Duration(seconds: 15)),
            ]);

            if (responses[0].statusCode == 200) {
              final vData = jsonDecode(responses[0].body)['verses'] as List<dynamic>;
              final Map<String, List<String>> tajweedTokensByVerse = {};

              if (responses[1].statusCode == 200) {
                final tAyahs = jsonDecode(responses[1].body)['data']['ayahs'] as List<dynamic>;
                for (final ta in tAyahs) {
                  final vKey = '${ta['surah']['number']}:${ta['numberInSurah']}';
                  final rawTokens = (ta['text'] ?? '').toString().trim().split(RegExp(r'\s+'));
                  tajweedTokensByVerse[vKey] = rawTokens;
                }
              }

              final Map<int, List<QuranWordItem>> linesMap = {};
              for (final v in vData) {
                final vKey = v['verse_key'] as String;
                final parts = vKey.split(':');
                final sNum = int.parse(parts[0]);
                final aNum = int.parse(parts[1]);
                final juz = v['juz_number'] ?? 1;
                final sName =
                    QuranIndexData.surahs.firstWhere((s) => s['n'] == sNum, orElse: () => {'name': ''})['name'];

                final wordsList = v['words'] as List<dynamic>;
                final tjList = tajweedTokensByVerse[vKey] ?? [];
                final actualWordCount = wordsList.where((w) => (w['char_type_name'] ?? 'word') == 'word').length;
                final countsMatch = actualWordCount == tjList.length;
                int wordIndexInVerse = 0;

                for (final w in wordsList) {
                  final lineNum = (w['line_number'] ?? 1) as int;
                  final charType = w['char_type_name'] ?? 'word';
                  final textUthmani = w['text_uthmani'] ?? '';
                  final meaning = (w['translation'] != null) ? (w['translation']['text'] ?? '') : '';

                  String tjRaw = '';
                  if (charType == 'word') {
                    if (countsMatch && wordIndexInVerse < tjList.length) {
                      tjRaw = tjList[wordIndexInVerse];
                    }
                    wordIndexInVerse++;
                  }

                  linesMap.putIfAbsent(lineNum, () => []);
                  linesMap[lineNum]!.add(QuranWordItem(
                    text: charType == 'end' ? '﴿${_toArabicDigits(aNum)}﴾' : textUthmani,
                    tajweedRaw: tjRaw,
                    wordMeaning: meaning,
                    verseKey: vKey,
                    surahNumber: sNum,
                    surahName: 'سورة $sName',
                    ayahNumber: aNum,
                    juz: juz,
                    lineNumber: lineNum,
                    isEnd: charType == 'end',
                  ));
                }
              }

              final sortedLineKeys = linesMap.keys.toList()..sort();
              final List<List<QuranWordItem>> orderedLines = sortedLineKeys.map((k) => linesMap[k]!).toList();
              await file.writeAsString(jsonEncode(orderedLines.map((l) => l.map((w) => w.toJson()).toList()).toList()));
            }
          } else {
            final res = await http
                .get(Uri.parse('https://api.alquran.cloud/v1/page/$p/${ed['api']}'))
                .timeout(const Duration(seconds: 15));
            if (res.statusCode == 200) {
              final ayahs = jsonDecode(res.body)['data']['ayahs'] as List<dynamic>;
              final List<QuranWordItem> allWords = [];
              for (final a in ayahs) {
                final sNum = a['surah']['number'];
                final sName = a['surah']['name'];
                final aNum = a['numberInSurah'];
                final vKey = '$sNum:$aNum';
                for (final t in (a['text'] ?? '').toString().trim().split(RegExp(r'\s+'))) {
                  if (t.isNotEmpty) {
                    allWords.add(QuranWordItem(
                      text: t,
                      verseKey: vKey,
                      surahNumber: sNum,
                      surahName: sName,
                      ayahNumber: aNum,
                      juz: a['juz'] ?? 1,
                      isEnd: false,
                    ));
                  }
                }
                allWords.add(QuranWordItem(
                  text: '﴿${_toArabicDigits(aNum)}﴾',
                  verseKey: vKey,
                  surahNumber: sNum,
                  surahName: sName,
                  ayahNumber: aNum,
                  juz: a['juz'] ?? 1,
                  isEnd: true,
                ));
              }
              final List<List<QuranWordItem>> lines = [];
              final perLine = (allWords.length / 15).ceil().clamp(1, 18);
              for (int i = 0; i < allWords.length; i += perLine) {
                lines.add(allWords.sublist(i, (i + perLine).clamp(0, allWords.length)));
              }
              await file.writeAsString(jsonEncode(lines.map((l) => l.map((w) => w.toJson()).toList()).toList()));
            }
          }
        } catch (_) {}
      }
      if (mounted) setState(() => _downloadProgress = p);
    }

    if (mounted) {
      setState(() => _downloadingTitle = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحميل ${ed['title']} كاملاً للعمل بدون إنترنت!')),
      );
    }
  }

  void _addCustomShamelaBook() {
    final q = _bookSearchCtrl.text.trim();
    if (q.isEmpty) return;
    final encoded = Uri.encodeComponent(q);
    setState(() {
      _myShamelaBooks.insert(0, {
        'title': 'بحث في الشاملة: $q',
        'url': 'https://shamela.ws/search?q=$encoded',
      });
      _bookSearchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المكتبة الشاملة والروايات'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'طبعات المصحف والروايات'),
              Tab(text: 'مكتبة التفاسير (بدون إنترنت)'),
              Tab(text: 'المكتبة الشاملة والكتب'),
              Tab(text: 'إعدادات التسميع'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                if (_downloadingTitle != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text('جاري تحميل $_downloadingTitle ($_downloadProgress / $_downloadTotal)...'),
                        LinearProgressIndicator(value: _downloadProgress / _downloadTotal),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _mushafEditions.length,
                    itemBuilder: (_, i) {
                      final ed = _mushafEditions[i];
                      final isSelected = ed['title'] == widget.currentEdition;
                      return ListTile(
                        leading: Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: Theme.of(context).primaryColor,
                        ),
                        title: Text(ed['title']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('المرجع: ${ed['source']}', style: const TextStyle(fontSize: 12)),
                        onTap: () => widget.onEditionSelected(ed['title']!),
                        trailing: IconButton(
                          icon: const Icon(Icons.download_for_offline),
                          tooltip: 'تحميل 604 صفحات بدون إنترنت',
                          onPressed: () => _downloadMushafOffline(ed),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            Column(
              children: [
                if (_downloadingTitle != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text('جاري تحميل $_downloadingTitle ($_downloadProgress / $_downloadTotal سورة)...'),
                        LinearProgressIndicator(value: _downloadProgress / _downloadTotal),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _tafsirBooks.length,
                    itemBuilder: (_, i) {
                      final t = _tafsirBooks[i];
                      final isDownloaded = _downloadedTafsirs.contains(t['api']);
                      return ListTile(
                        leading: Icon(Icons.menu_book, color: isDownloaded ? Colors.green : Colors.brown),
                        title: Text(t['title']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(isDownloaded
                            ? 'مُحمّل بالكامل في الهاتف (يعمل بدون إنترنت)'
                            : 'اضغط للتحميل الكامل في الهاتف'),
                        trailing: IconButton(
                          icon: Icon(isDownloaded ? Icons.check_circle : Icons.download_for_offline,
                              color: isDownloaded ? Colors.green : null),
                          onPressed: () => _downloadFullTafsirOffline(t),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _bookSearchCtrl,
                          decoration: const InputDecoration(
                            hintText: 'ابحث عن أي كتاب ديني في المكتبة الشاملة...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _addCustomShamelaBook,
                        child: const Text('بحث وإضافة'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _myShamelaBooks.length,
                      itemBuilder: (_, i) {
                        final b = _myShamelaBooks[i];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.library_books, color: Colors.teal),
                            title: Text(b['title']!),
                            subtitle: Text(b['url']!, style: const TextStyle(fontSize: 12)),
                            trailing: IconButton(
                              icon: const Icon(Icons.open_in_new),
                              onPressed: () => Share.share('${b['title']}\n${b['url']}'),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('مفتاح الذكاء الاصطناعي للتسميع (Groq Whisper API)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _apiCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'أدخل مفتاح API هنا',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () async {
                      final p = await SharedPreferences.getInstance();
                      await p.setString('key', _apiCtrl.text.trim());
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم حفظ مفتاح التسميع بنجاح!')),
                        );
                      }
                    },
                    child: const Text('حفظ المفتاح'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
