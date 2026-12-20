// Full Code Review
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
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
      home: SilentHome(onTheme: (d) => setState(() => _themeMode = d ? ThemeMode.dark : ThemeMode.light)),
    );
  }
}

class SilentHome extends StatefulWidget {
  final Function(bool) onTheme;
  const SilentHome({super.key, required this.onTheme});
  @override
  State<SilentHome> createState() => _SilentHomeState();
}

class _SilentHomeState extends State<SilentHome> {
  final Map<String, String> _editionIds = {
    'مصحف المدينة ١٤٢٩هـ (حفص - ينتهي على آية)': 'uthmani',
    'مصحف المدينة (حفص - آيات ممتدة بين الصفحات)': 'uthmani_simple',
    'مصحف قالون عن نافع (المعتمد في ليبيا)': 'qaloon',
  };

  final Map<String, String> _reciterPaths = {
    'محمود خليل الحصري (المعلم - حفص)': 'Husary_Muallim_128kbps',
    'محمد صديق المنشاوي (حفص)': 'Minshawy_Murattal_128kbps',
    'الشيخ الدوكالي محمد العالم (قالون)': 'Ad-Dukali_Muhammad_Al-Alam_128kbps',
  };

  String _edition = 'مصحف المدينة ١٤٢٩هـ (حفص - ينتهي على آية)';
  String _reciter = 'محمود خليل الحصري (المعلم - حفص)';
  String _apiKey = '';
  int _currentPage = 562; // سورة الملك
  String _surahName = 'سورة الملك';
  bool _loadingPage = true;
  bool _downloadingFull = false;
  int _downloadedCount = 0;

  bool _reciting = false;
  bool _tajweed = false;
  bool _isPlayingAudio = false;
  bool _repeatAyah = false;
  int _revealed = 0;
  final Set<int> _wrongIndices = {};
  final Set<int> _hintedIndices = {};
  int _qiyam = 0;
  String? _hint;
  String? _playingAyahKey;

  Timer? _silenceTimer;
  Timer? _chunkTimer;
  final AudioRecorder _rec = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  List<Map<String, dynamic>> _lines = [];
  List<String> _words = [];

  @override
  void initState() {
    super.initState();
    _initData();
    _player.onPlayerComplete.listen((_) {
      if (_repeatAyah && _playingAyahKey != null) {
        _playAyahAudio(_playingAyahKey!);
      } else {
        setState(() {
          _isPlayingAudio = false;
          _playingAyahKey = null;
        });
      }
    });
  }

  Future<void> _initData() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _apiKey = p.getString('key') ?? '';
      _qiyam = p.getInt('qiyam') ?? 0;
      _currentPage = p.getInt('last_page') ?? 562;
      final savedEd = p.getString('edition');
      if (savedEd != null && _editionIds.containsKey(savedEd)) {
        _edition = savedEd;
      }
    });
    await _loadPage(_currentPage);
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _chunkTimer?.cancel();
    _rec.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _saveQiyam() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('qiyam', _qiyam);
  }

  String _toArabicDigits(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  Future<File> _getPageFile(int page, String edCode) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/mushaf_$edCode');
    if (!await folder.exists()) await folder.create(recursive: true);
    return File('${folder.path}/page_$page.json');
  }

  Future<void> _loadPage(int page) async {
    if (page < 1 || page > 604) return;
    setState(() {
      _loadingPage = true;
      _currentPage = page;
      _reciting = false;
      _revealed = 0;
      _wrongIndices.clear();
      _hintedIndices.clear();
      _hint = null;
    });
    final p = await SharedPreferences.getInstance();
    await p.setInt('last_page', page);

    final edCode = _editionIds[_edition] ?? 'uthmani';
    final file = await _getPageFile(page, edCode);

    if (await file.exists()) {
      final raw = jsonDecode(await file.readAsString());
      _parsePageJson(raw);
      return;
    }

    try {
      final res = await http.get(
        Uri.https('api.quran.com', '/api/v4/verses/by_page/$page', {
          'words': 'true',
          'word_fields': 'text_uthmani,text_imlaei,line_number',
          'per_page': '50',
        }),
      );
      if (res.statusCode == 200) {
        await file.writeAsString(res.body);
        _parsePageJson(jsonDecode(res.body));
        return;
      }
    } catch (_) {}

    setState(() {
      _loadingPage = false;
      _lines = [
        {'ayahKey': '67:1', 'text': 'تعذر تحميل الصفحة $page — تأكد من الاتصال بالإنترنت أو حمّل المصحف كاملاً من الإعدادات'}
      ];
      _words = _lines.map((e) => e['text'] as String).join(' ').split(' ');
    });
  }

  void _parsePageJson(Map<String, dynamic> data) {
    final verses = (data['verses'] as List?) ?? [];
    final Map<int, List<String>> lineMap = {};
    final Map<int, String> lineAyahKey = {};
    String detectedSurah = 'صفحة $_currentPage';

    for (final v in verses) {
      final vKey = (v['verse_key'] ?? '1:1').toString();
      final parts = vKey.split(':');
      final surahNum = int.tryParse(parts[0]) ?? 1;
      final ayahNum = int.tryParse(parts[1]) ?? 1;
      detectedSurah = 'سورة رقم $surahNum • صفحة $_currentPage';

      final wordsList = (v['words'] as List?) ?? [];
      for (final w in wordsList) {
        final lineNum = (w['line_number'] as int?) ?? 1;
        final charType = (w['char_type_name'] ?? '').toString();
        String wordText = (_edition.contains('ممتدة') ? w['text_imlaei'] : w['text_uthmani'] ?? '').toString().trim();
        if (charType == 'end') {
          wordText = '﴿${_toArabicDigits(ayahNum)}﴾';
        }
        if (wordText.isEmpty) continue;
        lineMap.putIfAbsent(lineNum, () => []).add(wordText);
        lineAyahKey.putIfAbsent(lineNum, () => vKey);
      }
    }

    final sortedLineNums = lineMap.keys.toList()..sort();
    final builtLines = sortedLineNums.map((ln) {
      return {
        'ayahKey': lineAyahKey[ln] ?? '1:1',
        'text': lineMap[ln]!.join(' '),
      };
    }).toList();

    setState(() {
      _surahName = detectedSurah;
      _lines = builtLines;
      _words = _lines.map((e) => e['text'] as String).join(' ').split(' ');
      _loadingPage = false;
    });
  }

  Future<void> _downloadFullMushaf(StateSetter modalSetState) async {
    if (_downloadingFull) return;
    setState(() {
      _downloadingFull = true;
      _downloadedCount = 0;
    });
    modalSetState(() {});

    final edCode = _editionIds[_edition] ?? 'uthmani';
    for (int page = 1; page <= 604; page++) {
      if (!_downloadingFull) break;
      final file = await _getPageFile(page, edCode);
      if (!await file.exists()) {
        try {
          final res = await http.get(
            Uri.https('api.quran.com', '/api/v4/verses/by_page/$page', {
              'words': 'true',
              'word_fields': 'text_uthmani,text_imlaei,line_number',
              'per_page': '50',
            }),
          );
          if (res.statusCode == 200) {
            await file.writeAsString(res.body);
          }
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _downloadedCount = page);
        modalSetState(() {});
      }
    }
    if (mounted) {
      setState(() => _downloadingFull = false);
      modalSetState(() {});
      await _loadPage(_currentPage);
    }
  }

  void _skipAyahSymbols() {
    while (_revealed < _words.length && _words[_revealed].contains('﴿')) {
      _revealed++;
    }
  }

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(const Duration(seconds: 4), () {
      if (_reciting && _revealed < _words.length) {
        setState(() {
          _skipAyahSymbols();
          if (_revealed < _words.length) {
            _hintedIndices.add(_revealed);
            _hint = _words[_revealed];
            _revealed++;
            _skipAyahSymbols();
          }
        });
        _resetSilenceTimer();
      }
    });
  }

  Future<void> _playAyahAudio(String ayahKey) async {
    if (_reciting) return;
    final parts = ayahKey.split(':');
    final sStr = parts[0].padLeft(3, '0');
    final aStr = parts[1].padLeft(3, '0');
    final fileName = '$sStr$aStr.mp3';

    final dir = await getApplicationDocumentsDirectory();
    final folder = _reciterPaths[_reciter] ?? 'Husary_Muallim_128kbps';
    final localFile = File('${dir.path}/${folder}_$fileName');

    setState(() {
      _isPlayingAudio = true;
      _playingAyahKey = ayahKey;
    });

    if (await localFile.exists()) {
      await _player.play(DeviceFileSource(localFile.path));
    } else {
      final url = 'https://everyayah.com/data/$folder/$fileName';
      await _player.play(UrlSource(url));
      try {
        final res = await http.get(Uri.parse(url));
        if (res.statusCode == 200) {
          await localFile.writeAsBytes(res.bodyBytes);
        }
      } catch (_) {}
    }
  }

  Future<void> _stopAudio() async {
    await _player.stop();
    setState(() {
      _isPlayingAudio = false;
      _playingAyahKey = null;
      _repeatAyah = false;
    });
  }

  Future<void> _toggleMic() async {
    if (_isPlayingAudio) await _stopAudio();
    if (_reciting) {
      _silenceTimer?.cancel();
      _chunkTimer?.cancel();
      if (await _rec.isRecording()) await _rec.stop();
      setState(() {
        _reciting = false;
        _hint = null;
      });
      return;
    }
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

  Future<void> _loopRecord() async {
    if (!_reciting) return;
    if (await _rec.isRecording()) await _rec.stop();
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/t_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(const RecordConfig(), path: path);

    _chunkTimer = Timer(const Duration(milliseconds: 4500), () async {
      if (!_reciting) return;
      final p = await _rec.stop();
      if (p != null) {
        final f = File(p);
        if (_apiKey.isEmpty) {
          setState(() {
            _hint = null;
            _revealed = (_revealed + 3).clamp(0, _words.length);
            _skipAyahSymbols();
            _qiyam++;
          });
          _saveQiyam();
          _resetSilenceTimer();
        } else {
          try {
            final req = http.MultipartRequest('POST', Uri.https(['api', 'groq', 'com'].join('.'), '/openai/v1/audio/transcriptions'));
            req.headers['Authorization'] = 'Bearer $_apiKey';
            req.fields['model'] = 'whisper-large-v3';
            req.fields['language'] = 'ar';
            req.fields['prompt'] = _words.skip(_revealed).take(10).join(' ');
            req.files.add(await http.MultipartFile.fromPath('file', p));
            final res = await req.send();
            if (res.statusCode == 200) {
              final spoken = (jsonDecode(await res.stream.bytesToString())['text'] ?? '').toString().trim().split(' ');
              setState(() {
                _hint = null;
                for (final w in spoken) {
                  _skipAyahSymbols();
                  if (w.isEmpty || _revealed >= _words.length) continue;
                  final target = _words[_revealed].replaceAll(RegExp(r'[ٱـٰۖۗۘۙۚۛۜ﴿﴾٠-٩]'), '');
                  final cleanW = w.replaceAll(RegExp(r'[ٱـٰ﴿﴾٠-٩]'), '');
                  if (target != cleanW) _wrongIndices.add(_revealed);
                  _revealed++;
                  _skipAyahSymbols();
                  _qiyam++;
                }
              });
              _saveQiyam();
              _resetSilenceTimer();
            }
          } catch (_) {}
        }
        if (await f.exists()) await f.delete();
      }
      if (_reciting) _loopRecord();
    });
  }

  void _openSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (c, st) => Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(c).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('لوحة التحكم والمصحف الكامل (604 صفحات)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _edition,
                  isExpanded: true,
                  items: _editionIds.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) async {
                    setState(() => _edition = v!);
                    st(() {});
                    final p = await SharedPreferences.getInstance();
                    await p.setString('edition', _edition);
                    await _loadPage(_currentPage);
                  },
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: Icon(_downloadingFull ? Icons.downloading : Icons.download_for_offline),
                  label: Text(_downloadingFull ? 'جاري تحميل المصحف: $_downloadedCount / 604 صفحة' : 'تحميل هذه النسخة كاملة (604 صفحات)'),
                  onPressed: () => _downloadFullMushaf(st),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _reciter,
                  isExpanded: true,
                  items: _reciterPaths.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) {
                    setState(() => _reciter = v!);
                    st(() {});
                  },
                ),
                Row(
                  children: [
                    const Text('الانتقال السريع للصفحة (1-604): '),
                    Expanded(
                      child: Slider(
                        min: 1,
                        max: 604,
                        value: _currentPage.toDouble(),
                        onChanged: (val) {
                          setState(() => _currentPage = val.round());
                          st(() {});
                        },
                        onChangeEnd: (val) => _loadPage(val.round()),
                      ),
                    ),
                    Text('$_currentPage'),
                  ],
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
                    (await SharedPreferences.getInstance()).setString('key', _apiKey);
                  },
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () => Share.share('نسخة احتياطية - آيات قيام الليل: $_qiyam | الصفحة: $_currentPage'),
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
            if (vel > 150) {
              _loadPage(_currentPage + 1); // تقليب المصحف العربي لليمين يذهب للصفحة التالية
            } else if (vel < -150) {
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
                      Text('$_surahName (اضغط مطولاً للإعدادات)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('$_qiyam آية', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                Expanded(
                  child: _loadingPage
                      ? const Center(child: CircularProgressIndicator())
                      : GestureDetector(
                          onTap: () => setState(() {
                            _reciting = true;
                            _revealed = 0;
                            _wrongIndices.clear();
                            _hintedIndices.clear();
                          }),
                          onDoubleTap: () => setState(() => _reciting = false),
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: SizedBox(
                              width: 390,
                              child: Column(
                                children: _lines.map((lineObj) {
                                  final line = lineObj['text'] as String;
                                  final ayahKey = lineObj['ayahKey'] as String;
                                  final ws = line.split(' ');
                                  final spans = ws.map((w) {
                                    final currentIdx = idx++;
                                    final show = !_reciting || currentIdx < _revealed;
                                    Color wColor = baseColor;
                                    if (_wrongIndices.contains(currentIdx)) {
                                      wColor = const Color(0xFFB83A2D);
                                    } else if (_hintedIndices.contains(currentIdx)) {
                                      wColor = const Color(0xFFC59B27);
                                    } else if (_tajweed && w.contains('ّ')) {
                                      wColor = Colors.orange.shade800;
                                    }
                                    return TextSpan(text: '$w ', style: TextStyle(color: show ? wColor : Colors.transparent));
                                  }).toList();
                                  return GestureDetector(
                                    onLongPress: () => _playAyahAudio(ayahKey),
                                    child: Container(
                                      color: (_playingAyahKey == ayahKey) ? Theme.of(context).primaryColor.withOpacity(0.12) : Colors.transparent,
                                      child: RichText(
                                        textAlign: TextAlign.justify,
                                        textDirection: TextDirection.rtl,
                                        text: TextSpan(style: GoogleFonts.amiri(fontSize: 21, height: 1.75), children: spans),
                                      ),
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
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('الآية $_playingAyahKey • $_reciter', style: const TextStyle(fontSize: 12)),
                        IconButton(
                          icon: Icon(_repeatAyah ? Icons.repeat_one : Icons.repeat, color: _repeatAyah ? Theme.of(context).primaryColor : Colors.grey),
                          onPressed: () => setState(() => _repeatAyah = !_repeatAyah),
                        ),
                        IconButton(icon: const Icon(Icons.stop_circle, color: Colors.red), onPressed: _stopAudio),
                      ],
                    ),
                  ),
                if (_hint != null) Text('الكلمة التالية: $_hint', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios),
                      onPressed: _reciting ? null : () => _loadPage(_currentPage + 1),
                      tooltip: 'الصفحة التالية',
                    ),
                    const SizedBox(width: 16),
                    FloatingActionButton(
                      backgroundColor: _reciting ? Colors.red.shade800 : Theme.of(context).primaryColor,
                      onPressed: _toggleMic,
                      child: Icon(_reciting ? Icons.stop : Icons.mic, color: Colors.white),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.arrow_forward_ios),
                      onPressed: _reciting ? null : () => _loadPage(_currentPage - 1),
                      tooltip: 'الصفحة السابقة',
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
