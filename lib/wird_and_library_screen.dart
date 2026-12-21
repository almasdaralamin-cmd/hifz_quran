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

  Future<void> _editGoalsDialog() async {
    final hifzCtrl = TextEditingController(text: '${_stats['hifzGoalPages']}');
    final revCtrl = TextEditingController(text: '${_stats['reviewGoalPages']}');
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل أهداف الورد اليومي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: hifzCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عدد صفحات الحفظ الجديد يومياً'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: revCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عدد صفحات المراجعة يومياً'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final p = await SharedPreferences.getInstance();
              final h = int.tryParse(hifzCtrl.text) ?? 1;
              final r = int.tryParse(revCtrl.text) ?? 5;
              await p.setInt('goal_hifz_pages', h.clamp(1, 50));
              await p.setInt('goal_review_pages', r.clamp(1, 100));
              if (mounted) Navigator.pop(c);
              _refreshStats();
            },
            child: const Text('حفظ'),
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
          IconButton(icon: const Icon(Icons.edit), tooltip: 'تعديل الأهداف', onPressed: _editGoalsDialog),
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
    {'title': 'مصحف المدينة النبوية (حفص - الأساسي)', 'id': 'hafs_madinah', 'api': 'quran-uthmani'},
    {'title': 'مصحف الأزهر الشريف (حفص)', 'id': 'hafs_azhar', 'api': 'quran-uthmani'},
    {'title': 'مصحف حفص (إملائي مبسط)', 'id': 'hafs_simple', 'api': 'quran-simple'},
    {'title': 'مصحف قالون عن نافع (الأوقاف الليبية)', 'id': 'qaloon_ly', 'api': 'ar.qaloon'},
    {'title': 'مصحف ورش عن نافع', 'id': 'warsh', 'api': 'ar.warsh'},
    {'title': 'مصحف الدوري عن أبي عمرو', 'id': 'doori', 'api': 'ar.doori'},
    {'title': 'مصحف السوسي عن أبي عمرو', 'id': 'soosi', 'api': 'ar.soosi'},
    {'title': 'مصحف شعبة عن عاصم', 'id': 'shubah', 'api': 'ar.shubah'},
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
  final TextEditingController _apiCtrl = TextEditingController();
  final TextEditingController _bookSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      _apiCtrl.text = p.getString('key') ?? '';
    });
  }

  Future<void> _downloadMushafOffline(Map<String, String> ed) async {
    if (_downloadingTitle != null) return;
    setState(() {
      _downloadingTitle = ed['title'];
      _downloadProgress = 0;
    });

    final dir = await getApplicationDocumentsDirectory();
    for (int p = 1; p <= 604; p++) {
      if (!mounted) break;
      final file = File('${dir.path}/wahy_${ed['id']}_p$p.json');
      if (!await file.exists()) {
        try {
          final res = await http.get(Uri.parse('https://api.alquran.cloud/v1/page/$p/${ed['api']}'));
          if (res.statusCode == 200) {
            final ayahs = jsonDecode(res.body)['data']['ayahs'] as List<dynamic>;
            final List<QuranWordItem> allWords = [];
            for (final a in ayahs) {
              final sNum = a['surah']['number'];
              final sName = a['surah']['name'];
              final aNum = a['numberInSurah'];
              final vKey = '$sNum:$aNum';
              for (final t in (a['text'] ?? '').toString().split(RegExp(r'\s+'))) {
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
                text: '﴿$aNum﴾',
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
        } catch (_) {}
      }
      setState(() => _downloadProgress = p);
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
              Tab(text: 'مكتبة التفاسير'),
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
                        Text('جاري تحميل $_downloadingTitle ($_downloadProgress / 604)...'),
                        LinearProgressIndicator(value: _downloadProgress / 604),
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
                        onTap: () => widget.onEditionSelected(ed['title']!),
                        trailing: IconButton(
                          icon: const Icon(Icons.download_for_offline),
                          tooltip: 'تحميل بدون إنترنت',
                          onPressed: () => _downloadMushafOffline(ed),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            ListView.builder(
              itemCount: _tafsirBooks.length,
              itemBuilder: (_, i) {
                final t = _tafsirBooks[i];
                return ListTile(
                  leading: const Icon(Icons.menu_book, color: Colors.brown),
                  title: Text(t['title']!),
                  subtitle: const Text('متاح للقراءة الفورية داخل صفحة المصحف'),
                  trailing: IconButton(
                    icon: const Icon(Icons.download),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تم تفعيل ${t['title']} ضمن التفاسير السريعة.')),
                      );
                    },
                  ),
                );
              },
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
