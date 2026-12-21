import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'models_and_storage.dart';

class MushafWahyScreen extends StatefulWidget {
  final int initialPage;
  final String edition;
  final Function(int) onPageChanged;
  final Function(int) onStartReciteFromPage;
  final Function(bool) onThemeChanged;

  const MushafWahyScreen({
    super.key,
    required this.initialPage,
    required this.edition,
    required this.onPageChanged,
    required this.onStartReciteFromPage,
    required this.onThemeChanged,
  });

  @override
  State<MushafWahyScreen> createState() => _MushafWahyScreenState();
}

class _MushafWahyScreenState extends State<MushafWahyScreen> {
  final Map<String, Map<String, String>> _editionsConfig = {
    'مصحف المدينة النبوية (حفص - الأساسي)': {'id': 'hafs_madinah_v3', 'api': 'quran-uthmani', 'isHafs': 'true'},
    'مصحف الأزهر الشريف (حفص)': {'id': 'hafs_azhar_v3', 'api': 'quran-uthmani', 'isHafs': 'true'},
    'مصحف حفص (إملائي مبسط)': {'id': 'hafs_simple_v3', 'api': 'quran-simple', 'isHafs': 'false'},
    'مصحف قالون عن نافع (الأوقاف الليبية)': {'id': 'qaloon_ly_v3', 'api': 'ar.qaloon', 'isHafs': 'false'},
    'مصحف ورش عن نافع': {'id': 'warsh_v3', 'api': 'ar.warsh', 'isHafs': 'false'},
    'مصحف الدوري عن أبي عمرو': {'id': 'doori_v3', 'api': 'ar.doori', 'isHafs': 'false'},
    'مصحف السوسي عن أبي عمرو': {'id': 'soosi_v3', 'api': 'ar.soosi', 'isHafs': 'false'},
    'مصحف شعبة عن عاصم': {'id': 'shubah_v3', 'api': 'ar.shubah', 'isHafs': 'false'},
  };

  late int _currentPage;
  bool _loading = true;
  String? _error;
  List<List<QuranWordItem>> _pageLines = [];
  bool _fullScreenReading = false;
  bool _tajweedEnabled = true;
  final double _fontSize = 21.0;
  String _selectedTafsir = 'ar.muyassar';

  String? _bookmarkVerse;
  int _bookmarkPage = 1;

  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  String? _playingVerseKey;
  int _repeatCount = 1;
  int _currentRepeat = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _initSettings();
    _loadPage(_currentPage);

    _player.onPlayerComplete.listen((_) {
      if (_playingVerseKey != null && _currentRepeat + 1 < _repeatCount) {
        _currentRepeat++;
        _playVerse(_playingVerseKey!, resetRepeat: false);
      } else if (mounted) {
        setState(() {
          _isPlaying = false;
          _playingVerseKey = null;
          _currentRepeat = 0;
        });
      }
    });
  }

  Future<void> _initSettings() async {
    final bm = await AppStorage.getBookmark();
    final tj = await AppStorage.getTajweedEnabled();
    if (mounted) {
      setState(() {
        _bookmarkPage = bm['page'];
        _bookmarkVerse = bm['verse'];
        _tajweedEnabled = tj;
      });
    }
  }

  @override
  void didUpdateWidget(covariant MushafWahyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPage != widget.initialPage && widget.initialPage != _currentPage) {
      _loadPage(widget.initialPage);
    }
    if (oldWidget.edition != widget.edition) {
      _loadPage(_currentPage);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _toArabicDigits(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  String get _activeReciterFolder {
    if (widget.edition.contains('قالون')) {
      return 'Ad-Dukali_Muhammad_Al-Alam_128kbps';
    }
    return 'Husary_Muallim_128kbps';
  }

  List<TextSpan> _buildTajweedSpans(QuranWordItem word, Color baseColor) {
    if (!_tajweedEnabled || word.tajweedRaw.isEmpty || word.isEnd) {
      return [
        TextSpan(
          text: '${word.text} ',
          style: TextStyle(color: word.isEnd ? Theme.of(context).primaryColor : baseColor),
        )
      ];
    }

    final raw = word.tajweedRaw;
    final List<TextSpan> spans = [];
    final regex = RegExp(r'\[([a-z])(?::\d+)?\[([^\]]+)\]');
    int lastEnd = 0;

    for (final match in regex.allMatches(raw)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: raw.substring(lastEnd, match.start),
          style: TextStyle(color: baseColor),
        ));
      }
      final ruleCode = match.group(1) ?? '';
      final ruleText = match.group(2) ?? '';
      Color ruleColor = baseColor;

      switch (ruleCode) {
        case 'm':
        case 'p':
        case 'o':
          ruleColor = const Color(0xFFB71C1C);
          break;
        case 'n':
        case 'f':
        case 'g':
        case 'c':
        case 'i':
          ruleColor = const Color(0xFF1B5E20);
          break;
        case 'q':
          ruleColor = const Color(0xFF0D47A1);
          break;
        case 'h':
        case 'l':
        case 's':
          ruleColor = Colors.grey.shade600;
          break;
      }

      spans.add(TextSpan(text: ruleText, style: TextStyle(color: ruleColor)));
      lastEnd = match.end;
    }

    if (lastEnd < raw.length) {
      spans.add(TextSpan(text: raw.substring(lastEnd), style: TextStyle(color: baseColor)));
    }
    spans.add(const TextSpan(text: ' '));
    return spans;
  }

  Future<void> _loadPage(int page) async {
    setState(() {
      _currentPage = page;
      _loading = true;
      _error = null;
    });
    widget.onPageChanged(page);

    final cfg = _editionsConfig[widget.edition] ??
        {'id': 'hafs_madinah_v3', 'api': 'quran-uthmani', 'isHafs': 'true'};
    final isHafsUthmani = cfg['isHafs'] == 'true';

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/wahy_${cfg['id']}_p$page.json');

    if (await file.exists()) {
      try {
        final decoded = jsonDecode(await file.readAsString()) as List<dynamic>;
        setState(() {
          _pageLines = decoded
              .map((l) => (l as List<dynamic>).map((w) => QuranWordItem.fromJson(Map<String, dynamic>.from(w))).toList())
              .toList();
          _loading = false;
        });
        return;
      } catch (_) {}
    }

    try {
      if (isHafsUthmani) {
        final quranComUrl = Uri.parse(
            'https://api.quran.com/api/v4/verses/by_page/$page?language=ar&word_translation_language=ar&words=true&word_fields=text_uthmani,line_number&translation_fields=text');
        final tajweedUrl = Uri.parse('https://api.alquran.cloud/v1/page/$page/quran-tajweed');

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
            final sName = QuranIndexData.surahs.firstWhere((s) => s['n'] == sNum, orElse: () => {'name': ''})['name'];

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
          if (mounted) {
            setState(() {
              _pageLines = orderedLines;
              _loading = false;
            });
          }
        } else {
          throw Exception('HTTP ${responses[0].statusCode}');
        }
      } else {
        final res = await http
            .get(Uri.parse('https://api.alquran.cloud/v1/page/$page/${cfg['api']}'))
            .timeout(const Duration(seconds: 15));
        if (res.statusCode == 200) {
          final ayahs = jsonDecode(res.body)['data']['ayahs'] as List<dynamic>;
          final List<QuranWordItem> allWords = [];
          for (final a in ayahs) {
            final sNum = a['surah']['number'];
            final sName = a['surah']['name'];
            final aNum = a['numberInSurah'];
            final juz = a['juz'] ?? 1;
            final vKey = '$sNum:$aNum';
            final tokens = (a['text'] ?? '').toString().trim().split(RegExp(r'\s+'));
            for (final t in tokens) {
              if (t.isNotEmpty) {
                allWords.add(QuranWordItem(
                  text: t,
                  verseKey: vKey,
                  surahNumber: sNum,
                  surahName: sName,
                  ayahNumber: aNum,
                  juz: juz,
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
              juz: juz,
              isEnd: true,
            ));
          }

          final List<List<QuranWordItem>> lines = [];
          final perLine = (allWords.length / 15).ceil().clamp(1, 18);
          for (int i = 0; i < allWords.length; i += perLine) {
            lines.add(allWords.sublist(i, (i + perLine).clamp(0, allWords.length)));
          }

          await file.writeAsString(jsonEncode(lines.map((l) => l.map((w) => w.toJson()).toList()).toList()));
          if (mounted) {
            setState(() {
              _pageLines = lines;
              _loading = false;
            });
          }
        } else {
          throw Exception('HTTP ${res.statusCode}');
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'تعذر تحميل الصفحة $page. تأكد من الاتصال بالإنترنت أو حمّل المصحف من المكتبة.';
        });
      }
    }
  }

  Future<void> _playVerse(String verseKey, {bool resetRepeat = true}) async {
    if (resetRepeat) _currentRepeat = 0;
    final parts = verseKey.split(':');
    final fileName = '${parts[0].padLeft(3, '0')}${parts[1].padLeft(3, '0')}.mp3';
    final dir = await getApplicationDocumentsDirectory();
    final folder = _activeReciterFolder;
    final localFile = File('${dir.path}/${folder}_$fileName');

    setState(() {
      _isPlaying = true;
      _playingVerseKey = verseKey;
    });

    if (await localFile.exists()) {
      await _player.play(DeviceFileSource(localFile.path));
    } else {
      final url = 'https://everyayah.com/data/$folder/$fileName';
      await _player.play(UrlSource(url));
      http.get(Uri.parse(url)).then((r) {
        if (r.statusCode == 200) localFile.writeAsBytes(r.bodyBytes);
      }).catchError((_) {});
    }
  }

  void _showWordMeaningCard(QuranWordItem word) {
    final meaning = word.wordMeaning.isNotEmpty
        ? word.wordMeaning
        : 'اضغط على "التفسير والخيارات" لقراءة التفسير الكامل للآية';

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Theme.of(context).primaryColor,
        duration: const Duration(seconds: 4),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الكلمة: ${word.text} (${word.surahName} - آية ${_toArabicDigits(word.ayahNumber)})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 4),
            Text('المعنى: $meaning', style: const TextStyle(fontSize: 14)),
          ],
        ),
        action: SnackBarAction(
          label: 'التفسير والخيارات',
          textColor: Colors.amberAccent,
          onPressed: () => _showAyahBottomSheet(word),
        ),
      ),
    );
  }

  void _showAyahBottomSheet(QuranWordItem word) {
    String tafsirText = 'جاري جلب التفسير...';
    bool startedFetch = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (c, setModalState) {
          Future<void> loadTafsirOfflineFirst() async {
            final dir = await getApplicationDocumentsDirectory();
            final localFile = File('${dir.path}/tafsir_$_selectedTafsir.json');
            if (await localFile.exists()) {
              try {
                final map = jsonDecode(await localFile.readAsString()) as Map<String, dynamic>;
                final text = map[word.verseKey];
                if (text != null && text.toString().isNotEmpty) {
                  setModalState(() => tafsirText = text.toString());
                  return;
                }
              } catch (_) {}
            }
            try {
              final res = await http.get(Uri.parse('https://api.alquran.cloud/v1/ayah/${word.verseKey}/$_selectedTafsir'));
              if (res.statusCode == 200) {
                final data = jsonDecode(res.body);
                setModalState(() => tafsirText = data['data']['text'] ?? 'لا يتوفر نص للتفسير.');
              } else {
                setModalState(() => tafsirText = 'تعذر جلب التفسير. حمّل التفسير من المكتبة ليعمل بدون إنترنت.');
              }
            } catch (_) {
              setModalState(() => tafsirText = 'أنت غير متصل بالإنترنت. حمّل التفسير من تبويب (المكتبة) لقراءته بدون اتصال.');
            }
          }

          if (!startedFetch) {
            startedFetch = true;
            loadTafsirOfflineFirst();
          }

          final fullVerseText = _pageLines
              .expand((l) => l)
              .where((w) => w.verseKey == word.verseKey && !w.isEnd)
              .map((w) => w.text)
              .join(' ');

          return Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${word.surahName} • آية ${_toArabicDigits(word.ayahNumber)}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c)),
                    ],
                  ),
                  const Divider(),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(fullVerseText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.play_arrow, size: 18),
                        label: const Text('استماع'),
                        onPressed: () {
                          Navigator.pop(c);
                          _playVerse(word.verseKey);
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.repeat, size: 18),
                        label: const Text('تكرار 3 مرات'),
                        onPressed: () {
                          Navigator.pop(c);
                          setState(() => _repeatCount = 3);
                          _playVerse(word.verseKey);
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.bookmark_add, size: 18, color: Colors.red),
                        label: const Text('فاصل آخر قراءة'),
                        onPressed: () async {
                          await AppStorage.saveBookmark(_currentPage, word.verseKey, word.surahName);
                          setState(() {
                            _bookmarkPage = _currentPage;
                            _bookmarkVerse = word.verseKey;
                          });
                          if (mounted) Navigator.pop(c);
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.mic, size: 18, color: Colors.green),
                        label: const Text('سمّع الصفحة'),
                        onPressed: () {
                          Navigator.pop(c);
                          widget.onStartReciteFromPage(_currentPage);
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.share, size: 18),
                        label: const Text('مشاركة'),
                        onPressed: () {
                          Share.share('﴿$fullVerseText﴾ [${word.surahName}: ${_toArabicDigits(word.ayahNumber)}]');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('التفسير:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      DropdownButton<String>(
                        value: _selectedTafsir,
                        items: const [
                          DropdownMenuItem(value: 'ar.muyassar', child: Text('التفسير الميسر')),
                          DropdownMenuItem(value: 'ar.jalalayn', child: Text('تفسير الجلالين')),
                          DropdownMenuItem(value: 'ar.ibnkathir', child: Text('تفسير ابن كثير')),
                          DropdownMenuItem(value: 'ar.saadi', child: Text('تفسير السعدي')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setModalState(() {
                              _selectedTafsir = v;
                              tafsirText = 'جاري جلب التفسير...';
                            });
                            loadTafsirOfflineFirst();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(tafsirText, style: const TextStyle(fontSize: 16, height: 1.6)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openFullIndexSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => DefaultTabController(
        length: 2,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.78,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.bookmark, color: Colors.red),
                title: const Text('الانتقال إلى آخر قراءة (الفاصل)', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('صفحة ${_toArabicDigits(_bookmarkPage)} (آية $_bookmarkVerse)'),
                onTap: () {
                  Navigator.pop(c);
                  _loadPage(_bookmarkPage);
                },
              ),
              const TabBar(
                tabs: [
                  Tab(text: 'فهرس السور (١١٤)'),
                  Tab(text: 'الأجزاء (٣٠)'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    ListView.separated(
                      itemCount: QuranIndexData.surahs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final s = QuranIndexData.surahs[i];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            child: Text(_toArabicDigits(s['n']), style: const TextStyle(fontSize: 12)),
                          ),
                          title: Text('سورة ${s['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(s['type']),
                          trailing: Text('صفحة ${_toArabicDigits(s['p'])}',
                              style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)),
                          onTap: () {
                            Navigator.pop(c);
                            _loadPage(s['p']);
                          },
                        );
                      },
                    ),
                    ListView.separated(
                      itemCount: QuranIndexData.juzStartPages.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final jNum = i + 1;
                        final pNum = QuranIndexData.juzStartPages[i];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            child: Text(_toArabicDigits(jNum), style: const TextStyle(fontSize: 12)),
                          ),
                          title: Text('الجزء ${_toArabicDigits(jNum)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          trailing: Text('صفحة ${_toArabicDigits(pNum)}',
                              style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)),
                          onTap: () {
                            Navigator.pop(c);
                            _loadPage(pNum);
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahHeaderBanner(String surahName, int surahNumber) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.12),
        border: Border.all(color: Theme.of(context).primaryColor, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            surahName,
            style: GoogleFonts.amiri(fontSize: 19, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
          ),
          if (surahNumber != 1 && surahNumber != 9)
            Text(
              'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
              style: GoogleFonts.amiri(fontSize: 18, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFEAE6DF) : const Color(0xFF1C1B18);
    final frameColor = Theme.of(context).primaryColor.withOpacity(0.35);
    final isHafsUthmani = (_editionsConfig[widget.edition]?['isHafs'] ?? 'true') == 'true';

    final firstWord = _pageLines.isNotEmpty && _pageLines.first.isNotEmpty ? _pageLines.first.first : null;
    final headerSurah = firstWord?.surahName ?? 'القرآن الكريم';
    final headerJuz = firstWord != null ? 'الجزء ${_toArabicDigits(firstWord.juz)}' : '';

    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          onTap: () => setState(() => _fullScreenReading = !_fullScreenReading),
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v > 200 && _currentPage < 604) _loadPage(_currentPage + 1);
            if (v < -200 && _currentPage > 1) _loadPage(_currentPage - 1);
          },
          child: Column(
            children: [
              if (!_fullScreenReading)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: frameColor, width: 1)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.menu_book),
                            tooltip: 'فهرس السور والأجزاء',
                            onPressed: _openFullIndexSheet,
                          ),
                          Text(headerSurah, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      Text(headerJuz, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      Row(
                        children: [
                          if (isHafsUthmani)
                            IconButton(
                              icon: Icon(
                                Icons.palette,
                                color: _tajweedEnabled ? Colors.green.shade700 : Colors.grey,
                              ),
                              tooltip: 'تفعيل/إيقاف التجويد المرمّز',
                              onPressed: () async {
                                final next = !_tajweedEnabled;
                                await AppStorage.setTajweedEnabled(next);
                                setState(() => _tajweedEnabled = next);
                              },
                            ),
                          IconButton(
                            icon: const Icon(Icons.bookmark, color: Colors.red),
                            tooltip: 'آخر قراءة (صفحة $_bookmarkPage)',
                            onPressed: () => _loadPage(_bookmarkPage),
                          ),
                          IconButton(
                            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                            onPressed: () => widget.onThemeChanged(!isDark),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                    onPressed: () => _loadPage(_currentPage), child: const Text('إعادة المحاولة')),
                              ],
                            ),
                          )
                        : Container(
                            margin: const EdgeInsets.all(10),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: frameColor, width: 2),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: FittedBox(
                              fit: BoxFit.contain,
                              child: SizedBox(
                                width: 390,
                                child: Column(
                                  children: _pageLines.map((line) {
                                    final startsNewSurah = line.isNotEmpty &&
                                        line.first.ayahNumber == 1 &&
                                        line.first.verseKey.endsWith(':1') &&
                                        line.first == _pageLines.expand((l) => l).firstWhere((w) => w.surahNumber == line.first.surahNumber);

                                    return Column(
                                      children: [
                                        if (startsNewSurah)
                                          _buildSurahHeaderBanner(line.first.surahName, line.first.surahNumber),
                                        RichText(
                                          textAlign: TextAlign.justify,
                                          textDirection: TextDirection.rtl,
                                          text: TextSpan(
                                            style: GoogleFonts.amiri(fontSize: _fontSize, height: 1.85, color: textColor),
                                            children: line.map((w) {
                                              final isBookmarked =
                                                  w.verseKey == _bookmarkVerse && _currentPage == _bookmarkPage;
                                              final isPlayingThis = w.verseKey == _playingVerseKey;

                                              return TextSpan(
                                                children: _buildTajweedSpans(w, textColor),
                                                style: TextStyle(
                                                  backgroundColor: isPlayingThis
                                                      ? Theme.of(context).primaryColor.withOpacity(0.18)
                                                      : isBookmarked
                                                          ? Colors.red.withOpacity(0.12)
                                                          : Colors.transparent,
                                                ),
                                                recognizer: TapGestureRecognizer()
                                                  ..onTap = () => _showWordMeaningCard(w),
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ),
              ),

              if (!_fullScreenReading && _tajweedEnabled && isHafsUthmani)
                const Padding(
                  padding: EdgeInsets.only(bottom: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('• مدود ', style: TextStyle(color: Color(0xFFB71C1C), fontSize: 11, fontWeight: FontWeight.bold)),
                      Text('• غنة وإدغام وإخفاء ', style: TextStyle(color: Color(0xFF1B5E20), fontSize: 11, fontWeight: FontWeight.bold)),
                      Text('• قلقلة ', style: TextStyle(color: Color(0xFF0D47A1), fontSize: 11, fontWeight: FontWeight.bold)),
                      Text('• لا يُنطق', style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),

              if (_isPlaying)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  color: Theme.of(context).primaryColor.withOpacity(0.12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('تلاوة الآية $_playingVerseKey (تكرار: ${_currentRepeat + 1}/$_repeatCount)'),
                      const SizedBox(width: 12),
                      IconButton(
                        icon: const Icon(Icons.stop_circle, color: Colors.red),
                        onPressed: () {
                          _player.stop();
                          setState(() {
                            _isPlaying = false;
                            _playingVerseKey = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),

              if (!_fullScreenReading)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _currentPage < 604 ? () => _loadPage(_currentPage + 1) : null,
                      ),
                      Text(
                        'صفحة ${_toArabicDigits(_currentPage)} • ${widget.edition.split('(').first.trim()}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _currentPage > 1 ? () => _loadPage(_currentPage - 1) : null,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
