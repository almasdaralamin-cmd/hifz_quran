// @coderabbitai full review
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WakelockPlus.enable();
  runApp(const HifzAlQuranApp());
}

class HifzAlQuranApp extends StatefulWidget {
  const HifzAlQuranApp({super.key});
  @override
  State<HifzAlQuranApp> createState() => _HifzAlQuranAppState();
}

class _HifzAlQuranAppState extends State<HifzAlQuranApp> {
  ThemeMode _themeMode = ThemeMode.system;
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'حفظ القرآن',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'LY'),
      supportedLocales: const [Locale('ar', 'LY'), Locale('ar', 'SA')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _themeMode,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFFAF6EE),
        primaryColor: const Color(0xFF0F4C3A),
        textTheme: GoogleFonts.amiriTextTheme(),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121514),
        primaryColor: const Color(0xFF1B7A5E),
        textTheme: GoogleFonts.amiriTextTheme(ThemeData.dark().textTheme),
      ),
      home: SilentHome(
        onTheme: (d) => setState(() => _themeMode = d ? ThemeMode.dark : ThemeMode.light),
      ),
    );
  }
}

class QuranWordItem {
  final String text;
  final String verseKey;
  final bool isEnd;
  QuranWordItem({required this.text, required this.verseKey, required this.isEnd});
  Map<String, dynamic> toJson() => {'t': text, 'v': verseKey, 'e': isEnd};
  factory QuranWordItem.fromJson(Map<String, dynamic> j) =>
      QuranWordItem(text: j['t'] ?? '', verseKey: j['v'] ?? '1:1', e: j['e'] ?? false);
}

class SilentHome extends StatefulWidget {
  final Function(bool) onTheme;
  const SilentHome({super.key, required this.onTheme});
  @override
  State<SilentHome> createState() => _SilentHomeState();
}

class _SilentHomeState extends State<SilentHome> {
  final Map<String, Map<String, String>> _editionsMap = {
    'مصحف المدينة ١٤٢٩هـ (حفص - ينتهي على آية)': {'id': 'hafs_uthmani', 'api': 'quran-uthmani'},
    'مصحف قالون عن نافع (المعتمد في ليبيا)': {'id': 'qaloon', 'api': 'ar.qaloon'},
    'مصحف حفص (إملائي مبسط للمراجعة)': {'id': 'hafs_simple', 'api': 'quran-simple'},
  };

  final Map<String, String> _reciterPaths = {
    'محمود خليل الحصري (المعلم - حفص)': 'Husary_Muallim_128kbps',
    'محمد صديق المنشاوي (حفص)': 'Minshawy_Murattal_128kbps',
    'الشيخ الدوكالي محمد العالم (قالون)': 'Ad-Dukali_Muhammad_Al-Alam_128kbps',
  };

  String _edition = 'مصحف المدينة ١٤٢٩هـ (حفص - ينتهي على آية)';
  String _reciter = 'محمود خليل الحصري (المعلم - حفص)';
  String _apiKey = '';
  bool _persistKey = false;

  int _currentPage = 562; // سورة الملك
  int _loadToken = 0;
  bool _loadingPage = false;
  String? _pageError;
  List<List<QuranWordItem>> _pageLines = [];
  List<QuranWordItem> _flatWords = [];

  bool _isDownloadingAll = false;
  int _downloadedPagesCount = 0;
  int _failedPagesCount = 0;

  bool _reciting = false;
  bool _tajweed = false;
  bool _isPlayingAudio = false;
  bool _repeatAyah = false;
  int _revealed = 0;
  final Set<int> _wrongIndices = {};
  final Set<int> _hintedIndices = {};
  int _qiyamVerses = 0;
  String? _hint;
  String? _playingVerseKey;

  Timer? _silenceTimer;
  Timer? _chunkTimer;
  final AudioRecorder _rec = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _initPrefs();
    _player.onPlayerComplete.listen((_) {
      if (_repeatAyah && _playingVerseKey != null) {
        _playVerseAudio(_playingVerseKey!);
      } else if (mounted) {
        setState(() {
          _isPlayingAudio = false;
          _playingVerseKey = null;
        });
      }
    });
  }

  Future<void> _initPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _persistKey = p.getBool('persist_key') ?? false;
      _apiKey = _persistKey ? (p.getString('key') ?? '') : '';
      _qiyamVerses = p.getInt('qiyam_verses') ?? 0;
      _currentPage = p.getInt('last_page') ?? 562;
      final savedEd = p.getString('edition');
      if (savedEd != null && _editionsMap.containsKey(savedEd)) {
        _edition = savedEd;
      }
    });
    await _loadPage(_currentPage);
  }

  @override
  void dispose() {
    _stopRecitation(resetState: false);
    _player.dispose();
    _rec.dispose();
    super.dispose();
  }

  Future<void> _saveQiyam() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('qiyam_verses', _qiyamVerses);
  }

  String _normalizeArabic(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640﴿﴾٠-٩0-9،؛؟.!«»\(\)\[\]]'), '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'ء')
        .replaceAll('ئ', 'ء')
        .trim();
  }

  Future<List<List<QuranWordItem>>?> _fetchAndParsePage(int page, String editionKey) async {
    final edInfo = _editionsMap[editionKey]!;
    final edId = edInfo['id']!;
    final apiEdition = edInfo['api']!;
    final dir = await getApplicationDocumentsDirectory();
    final cacheFile = File('${dir.path}/mushaf_${edId}_p$page.json');

    if (await cacheFile.exists()) {
      try {
        final raw = await cacheFile.readAsString();
        final decoded = jsonDecode(raw) as List<dynamic>;
        return decoded
            .map((line) => (line as List<dynamic>)
                .map((w) => QuranWordItem.fromJson(Map<String, dynamic>.from(w)))
                .toList())
            .toList();
      } catch (_) {
        if (await cacheFile.exists()) await cacheFile.delete();
      }
    }

    try {
      final url = Uri.parse('https://api.alquran.cloud/v1/page/$page/$apiEdition');
      final res = await http.get(url).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;

      final body = jsonDecode(res.body);
      if (body['code'] != 200 || body['data'] == null) return null;
      final ayahs = body['data']['ayahs'] as List<dynamic>;
      if (ayahs.isEmpty) return null;

      final List<QuranWordItem> allWords = [];
      for (final a in ayahs) {
        final surahNum = a['surah']['number'];
        final ayahNum = a['numberInSurah'];
        final vKey = '$surahNum:$ayahNum';
        final text = (a['text'] ?? '').toString().trim();
        final tokens = text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
        for (int i = 0; i < tokens.length; i++) {
          allWords.add(QuranWordItem(text: tokens[i], verseKey: vKey, isEnd: false));
        }
        allWords.add(QuranWordItem(text: '﴿${_toArabicDigits(ayahNum)}﴾', verseKey: vKey, isEnd: true));
      }

      // تقسيم الصفحة إلى 15 سطراً متوازناً للحفظ البصري
      final List<List<QuranWordItem>> lines = [];
      const int targetLines = 15;
      final int perLine = (allWords.length / targetLines).ceil().clamp(1, 20);
      for (int i = 0; i < allWords.length; i += perLine) {
        lines.add(allWords.sublist(i, (i + perLine).clamp(0, allWords.length)));
      }

      // التحقق من صحة البيانات قبل الحفظ في الكاش
      if (lines.isNotEmpty) {
        final serialized = jsonEncode(lines.map((l) => l.map((w) => w.toJson()).toList()).toList());
        await cacheFile.writeAsString(serialized);
      }
      return lines;
    } catch (_) {
      return null;
    }
  }

  String _toArabicDigits(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  Future<void> _loadPage(int page) async {
    if (_reciting) await _stopRecitation();
    final int token = ++_loadToken;
    final String requestedEdition = _edition;
    setState(() {
      _currentPage = page;
      _loadingPage = true;
      _pageError = null;
    });
    (await SharedPreferences.getInstance()).setInt('last_page', page);

    final lines = await _fetchAndParsePage(page, requestedEdition);
    if (!mounted || token != _loadToken || _edition != requestedEdition) return;

    if (lines == null || lines.isEmpty) {
      setState(() {
        _loadingPage = false;
        _pageError = 'تعذر تحميل الصفحة $page. تحقق من الإنترنت واضغط لإعادة المحاولة.';
      });
      return;
    }

    setState(() {
      _pageLines = lines;
      _flatWords = lines.expand((l) => l).toList();
      _revealed = 0;
      _wrongIndices.clear();
      _hintedIndices.clear();
      _hint = null;
      _loadingPage = false;
    });
  }

  Future<void> _downloadFullMushaf() async {
    if (_isDownloadingAll) return;
    final String targetEdition = _edition;
    setState(() {
      _isDownloadingAll = true;
      _downloadedPagesCount = 0;
      _failedPagesCount = 0;
    });

    for (int p = 1; p <= 604; p++) {
      if (!mounted) break;
      final res = await _fetchAndParsePage(p, targetEdition);
      if (!mounted) break;
      setState(() {
        if (res != null && res.isNotEmpty) {
          _downloadedPagesCount++;
        } else {
          _failedPagesCount++;
        }
      });
    }

    if (mounted) {
      setState(() => _isDownloadingAll = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('اكتمل التحميل: $_downloadedPagesCount صفحة بنجاح، $_failedPagesCount تعذرت.'),
        ),
      );
    }
  }

  void _skipVerseSymbols() {
    while (_revealed < _flatWords.length && _flatWords[_revealed].isEnd) {
      _revealed++;
      _qiyamVerses++;
    }
  }

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    // 7 ثوانٍ لتجنب تداخل التلميح مع مدة تسجيل المقطع (4.5 ثوانٍ) + زمن الإرسال
    _silenceTimer = Timer(const Duration(seconds: 7), () {
      if (_reciting && _revealed < _flatWords.length) {
        setState(() {
          _skipVerseSymbols();
          if (_revealed < _flatWords.length) {
            _hintedIndices.add(_revealed);
            _hint = _flatWords[_revealed].text;
            _revealed++;
            _skipVerseSymbols();
          }
        });
        _saveQiyam();
        _resetSilenceTimer();
      }
    });
  }

  Future<void> _playVerseAudio(String verseKey) async {
    if (_reciting) await _stopRecitation();
    final parts = verseKey.split(':');
    if (parts.length != 2) return;
    final surahStr = parts[0].padLeft(3, '0');
    final ayahStr = parts[1].padLeft(3, '0');
    final fileName = '$surahStr$ayahStr.mp3';

    final dir = await getApplicationDocumentsDirectory();
    final folder = _reciterPaths[_reciter] ?? 'Husary_Muallim_128kbps';
    final localFile = File('${dir.path}/${folder}_$fileName');

    setState(() {
      _isPlayingAudio = true;
      _playingVerseKey = verseKey;
    });

    if (await localFile.exists()) {
      await _player.play(DeviceFileSource(localFile.path));
    } else {
      final url = 'https://everyayah.com/data/$folder/$fileName';
      await _player.play(UrlSource(url));
      try {
        final res = await http.get(Uri.parse(url));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          await localFile.writeAsBytes(res.bodyBytes);
        }
      } catch (_) {}
    }
  }

  Future<void> _stopAudio() async {
    await _player.stop();
    if (mounted) {
      setState(() {
        _isPlayingAudio = false;
        _playingVerseKey = null;
        _repeatAyah = false;
      });
    }
  }

  Future<void> _startRecitation() async {
    if (_apiKey.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال مفتاح Groq Whisper API أولاً من لوحة التحكم لتفعيل التسميع الذكي.')),
      );
      _openSheet();
      return;
    }
    if (_flatWords.isEmpty) return;
    if (_isPlayingAudio) await _stopAudio();
    if (!await _rec.hasPermission()) return;

    setState(() {
      _reciting = true;
      _revealed = 0;
      _wrongIndices.clear();
      _hintedIndices.clear();
      _hint = null;
    });
    _resetSilenceTimer();
    _loopRecord();
  }

  Future<void> _stopRecitation({bool resetState = true}) async {
    _silenceTimer?.cancel();
    _chunkTimer?.cancel();
    try {
      if (await _rec.isRecording()) {
        final path = await _rec.stop();
        if (path != null) {
          final f = File(path);
          if (await f.exists()) await f.delete();
        }
      }
    } catch (_) {}
    if (resetState && mounted) {
      setState(() {
        _reciting = false;
        _hint = null;
      });
    }
  }

  Future<void> _toggleMic() async {
    if (_reciting) {
      await _stopRecitation();
    } else {
      await _startRecitation();
    }
  }

  Future<void> _loopRecord() async {
    if (!_reciting) return;
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/t_${DateTime.now().millisecondsSinceEpoch}.m4a';
    try {
      if (await _rec.isRecording()) await _rec.stop();
      await _rec.start(const RecordConfig(), path: path);
    } catch (_) {
      return;
    }

    _chunkTimer = Timer(const Duration(milliseconds: 4500), () async {
      String? recordedPath;
      try {
        if (await _rec.isRecording()) {
          recordedPath = await _rec.stop();
        }
      } catch (_) {}

      if (recordedPath != null) {
        final f = File(recordedPath);
        if (_reciting && _apiKey.trim().isNotEmpty) {
          try {
            final req = http.MultipartRequest(
              'POST',
              Uri.https(['api', 'groq', 'com'].join('.'), '/openai/v1/audio/transcriptions'),
            );
            req.headers['Authorization'] = 'Bearer ${_apiKey.trim()}';
            req.fields['model'] = 'whisper-large-v3';
            req.fields['language'] = 'ar';
            req.fields['prompt'] = _flatWords
                .skip(_revealed)
                .where((w) => !w.isEnd)
                .take(12)
                .map((w) => w.text)
                .join(' ');
            req.files.add(await http.MultipartFile.fromPath('file', recordedPath));

            final res = await req.send();
            if (res.statusCode == 200 && _reciting && mounted) {
              final rawText = (jsonDecode(await res.stream.bytesToString())['text'] ?? '').toString();
              final spokenTokens = rawText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
              if (spokenTokens.isNotEmpty) {
                _silenceTimer?.cancel();
                setState(() {
                  _hint = null;
                  for (final w in spokenTokens) {
                    _skipVerseSymbols();
                    if (_revealed >= _flatWords.length) break;
                    final cleanTarget = _normalizeArabic(_flatWords[_revealed].text);
                    final cleanSpoken = _normalizeArabic(w);
                    if (cleanSpoken.isEmpty) continue;
                    if (cleanTarget != cleanSpoken) {
                      _wrongIndices.add(_revealed);
                    }
                    _revealed++;
                    _skipVerseSymbols();
                  }
                });
                await _saveQiyam();
                _resetSilenceTimer();
              }
            }
          } catch (_) {}
        }
        if (await f.exists()) await f.delete();
      }
      if (_reciting && _revealed < _flatWords.length) {
        _loopRecord();
      } else if (_reciting && _revealed >= _flatWords.length) {
        await _stopRecitation();
      }
    });
  }

  void _openSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (c, st) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(c).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('لوحة التحكم والمنهج الشرعي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _edition,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'طبعة المصحف والرواية'),
                  items: _editionsMap.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) {
                    if (v != null && v != _edition) {
                      setState(() => _edition = v);
                      st(() {});
                      _loadPage(_currentPage);
                    }
                  },
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _isDownloadingAll
                      ? null
                      : () {
                          Navigator.pop(c);
                          _downloadFullMushaf();
                        },
                  icon: const Icon(Icons.download_for_offline),
                  label: const Text('تحميل المصحف كاملاً (604 صفحات) للعمل بدون إنترنت'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _reciter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'القارئ للتلاوة الصوتية'),
                  items: _reciterPaths.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _reciter = v);
                      st(() {});
                    }
                  },
                ),
                SwitchListTile(
                  title: const Text('التجويد الملون الهادئ'),
                  value: _tajweed,
                  onChanged: (v) {
                    setState(() => _tajweed = v);
                    st(() {});
                  },
                ),
                SwitchListTile(
                  title: const Text('الوضع الليلي (#121514)'),
                  value: Theme.of(context).brightness == Brightness.dark,
                  onChanged: (v) {
                    widget.onTheme(v);
                    st(() {});
                  },
                ),
                TextFormField(
                  initialValue: _apiKey,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'مفتاح Groq Whisper API'),
                  onChanged: (v) async {
                    _apiKey = v.trim();
                    if (_persistKey) {
                      (await SharedPreferences.getInstance()).setString('key', _apiKey);
                    }
                  },
                ),
                SwitchListTile(
                  title: const Text('حفظ مفتاح API في الهاتف (للاستخدام الشخصي)'),
                  value: _persistKey,
                  onChanged: (v) async {
                    setState(() => _persistKey = v);
                    st(() {});
                    final p = await SharedPreferences.getInstance();
                    await p.setBool('persist_key', v);
                    if (v) {
                      await p.setString('key', _apiKey);
                    } else {
                      await p.remove('key');
                    }
                  },
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () => Share.share('نسخة احتياطية - آيات قيام الليل المكتملة: $_qiyamVerses'),
                  child: const Text('نسخ احتياطي لتقدمي'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFFEAE6DF) : const Color(0xFF1C1B18);
    int idx = 0;

    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          onHorizontalDragEnd: (d) {
            if (_reciting) return;
            final vel = d.primaryVelocity ?? 0;
            // في المصحف العربي: السحب لليمين يذهب للصفحة التالية، ولليسار للصفحة السابقة
            if (vel > 200 && _currentPage < 604) {
              _loadPage(_currentPage + 1);
            } else if (vel < -200 && _currentPage > 1) {
              _loadPage(_currentPage - 1);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                GestureDetector(
                  onLongPress: _openSheet,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('صفحة $_currentPage / 604 • اضغط مطولاً للإعدادات', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('$_qiyamVerses آية (قيام الليل)', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                if (_isDownloadingAll)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        LinearProgressIndicator(value: (_downloadedPagesCount + _failedPagesCount) / 604),
                        Text('جاري تحميل المصحف: $_downloadedPagesCount / 604 (تعذر: $_failedPagesCount)', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                Expanded(
                  child: _loadingPage
                      ? const Center(child: CircularProgressIndicator())
                      : _pageError != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_pageError!, textAlign: TextAlign.center),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    onPressed: () => _loadPage(_currentPage),
                                    child: const Text('إعادة المحاولة'),
                                  ),
                                ],
                              ),
                            )
                          : GestureDetector(
                              onTap: () {
                                if (!_reciting) _startRecitation();
                              },
                              onDoubleTap: () {
                                if (_reciting) _stopRecitation();
                              },
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: SizedBox(
                                  width: 390,
                                  child: Column(
                                    children: _pageLines.map((lineWords) {
                                      final spans = lineWords.map((wObj) {
                                        final currentIdx = idx++;
                                        final show = !_reciting || currentIdx < _revealed;
                                        Color wColor = baseColor;
                                        if (_wrongIndices.contains(currentIdx)) {
                                          wColor = const Color(0xFFB83A2D);
                                        } else if (_hintedIndices.contains(currentIdx)) {
                                          wColor = const Color(0xFFC59B27);
                                        } else if (_tajweed && wObj.text.contains('ّ')) {
                                          wColor = Colors.orange.shade800;
                                        }
                                        final isPlayingThisVerse = _playingVerseKey == wObj.verseKey;
                                        return TextSpan(
                                          text: '${wObj.text} ',
                                          style: TextStyle(
                                            color: show ? wColor : Colors.transparent,
                                            backgroundColor: isPlayingThisVerse
                                                ? Theme.of(context).primaryColor.withOpacity(0.15)
                                                : Colors.transparent,
                                          ),
                                          recognizer: LongPressGestureRecognizer()
                                            ..onLongPress = () => _playVerseAudio(wObj.verseKey),
                                        );
                                      }).toList();

                                      return RichText(
                                        textAlign: TextAlign.justify,
                                        textDirection: TextDirection.rtl,
                                        text: TextSpan(
                                          style: GoogleFonts.amiri(fontSize: 21, height: 1.8),
                                          children: spans,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ),
                ),
                if (_isPlayingAudio)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('الآية $_playingVerseKey', style: const TextStyle(fontSize: 12)),
                        IconButton(
                          icon: Icon(_repeatAyah ? Icons.repeat_one : Icons.repeat,
                              color: _repeatAyah ? Theme.of(context).primaryColor : Colors.grey),
                          onPressed: () => setState(() => _repeatAyah = !_repeatAyah),
                        ),
                        IconButton(icon: const Icon(Icons.stop_circle, color: Colors.red), onPressed: _stopAudio),
                      ],
                    ),
                  ),
                if (_hint != null)
                  Text('الكلمة التالية: $_hint', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: (!_reciting && _currentPage < 604) ? () => _loadPage(_currentPage + 1) : null,
                    ),
                    const SizedBox(width: 16),
                    FloatingActionButton(
                      backgroundColor: _reciting ? Colors.red.shade800 : Theme.of(context).primaryColor,
                      onPressed: _toggleMic,
                      child: Icon(_reciting ? Icons.stop : Icons.mic, color: Colors.white),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: (!_reciting && _currentPage > 1) ? () => _loadPage(_currentPage - 1) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
