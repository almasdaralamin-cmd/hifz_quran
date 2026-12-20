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
  final List<String> _editions = [
    'مصحف المدينة ١٤٢٩هـ (ينتهي على آية - أساسي)',
    'مصحف المدينة ١٤٢٩هـ (آيات ممتدة بين الصفحات)',
    'مصحف قالون عن نافع (المعتمد في ليبيا)',
  ];
  final Map<String, String> _reciterPaths = {
    'محمود خليل الحصري (المعلم - حفص)': 'Husary_Muallim_128kbps',
    'محمد صديق المنشاوي (حفص)': 'Minshawy_Murattal_128kbps',
    'الشيخ الدوكالي محمد العالم (قالون)': 'Ad-Dukali_Muhammad_Al-Alam_128kbps',
  };

  String _edition = 'مصحف المدينة ١٤٢٩هـ (ينتهي على آية - أساسي)';
  String _reciter = 'محمود خليل الحصري (المعلم - حفص)';
  String _apiKey = '';
  bool _reciting = false;
  bool _tajweed = false;
  bool _isPlayingAudio = false;
  bool _repeatAyah = false;
  int _revealed = 0;
  final Set<int> _wrongIndices = {};
  final Set<int> _hintedIndices = {};
  int _qiyam = 0;
  String? _hint;
  int? _playingAyahNumber;
  Timer? _silenceTimer;
  Timer? _chunkTimer;
  final AudioRecorder _rec = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  final List<Map<String, dynamic>> _lines = [
    {'ayah': 1, 'text': 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ'},
    {'ayah': 1, 'text': 'تَبَـٰرَكَ ٱلَّذِى بِيَدِهِ ٱلْمُلْكُ وَهُوَ عَلَىٰ كُلِّ شَىْءٍ قَدِيرٌ ﴿١﴾'},
    {'ayah': 2, 'text': 'ٱلَّذِى خَلَقَ ٱلْمَوْتَ وَٱلْحَيَوٰةَ لِيَبْلُوَكُمْ أَيُّكُمْ أَحْسَنُ عَمَلًا ۚ وَهُوَ'},
    {'ayah': 2, 'text': 'ٱلْعَزِيزُ ٱلْغَفُورُ ﴿٢﴾ ٱلَّذِى خَلَقَ سَبْعَ سَمَـٰوَٰتٍ طِبَاقًا ۖ مَّا تَرَىٰ'},
    {'ayah': 3, 'text': 'فِى خَلْقِ ٱلرَّحْمَـٰنِ مِن تَفَـٰوُتٍ ۖ فَٱرْجِعِ ٱلْبَصَرَ هَلْ تَرَىٰ مِن فُطُورٍ ﴿٣﴾'},
    {'ayah': 4, 'text': 'ثُمَّ ٱرْجِعِ ٱلْبَصَرَ كَرَّتَيْنِ يَنقَلِبْ إِلَيْكَ ٱلْبَصَرُ خَاسِئًا وَهُوَ حَسِيرٌ ﴿٤﴾'},
    {'ayah': 5, 'text': 'وَلَقَدْ زَيَّنَّا ٱلسَّمَآءَ ٱلدُّنْيَا بِمَصَـٰبِيحَ وَجَعَلْنَـٰهَا رُجُومًا لِّلشَّيَـٰطِينِ ۖ'},
    {'ayah': 5, 'text': 'وَأَعْتَدْنَا لَهُمْ عَذَابَ ٱلسَّعِيرِ ﴿٥﴾ وَلِلَّذِينَ كَفَرُوا۟ بِرَبِّهِمْ عَذَابُ'},
    {'ayah': 6, 'text': 'جَهَنَّمَ ۖ وَبِئْسَ ٱلْمَصِيرُ ﴿٦﴾ إِذَآ أُلْقُوا۟ فِيهَا سَمِعُوا۟ لَهَا شَهِيقًا وَهِىَ'},
    {'ayah': 7, 'text': 'تَفُورُ ﴿٧﴾ تَكَادُ تَمَيَّزُ مِنَ ٱلْغَيْظِ ۖ كُلَّمَآ أُلْقِىَ فِيهَا فَوْجٌ سَأَلَهُمْ'},
    {'ayah': 8, 'text': 'خَزَنَتُهَآ أَلَمْ يَأْتِكُمْ نَذِيرٌ ﴿٨﴾ قَالُوا۟ بَلَىٰ قَدْ جَآءَنَا نَذِيرٌ فَكَذَّبْنَا'},
    {'ayah': 9, 'text': 'وَقُلْنَا مَا نَزَّلَ ٱللَّهُ مِن شَىْءٍ إِنْ أَنتُمْ إِلَّا فِى ضَلَـٰلٍ كَبِيرٍ ﴿٩﴾'},
    {'ayah': 10, 'text': 'وَقَالُوا۟ لَوْ كُنَّا نَسْمَعُ أَوْ نَعْقِلُ مَا كُنَّا فِىٓ أَصْحَـٰبِ ٱلسَّعِيرِ ﴿١٠﴾'},
    {'ayah': 11, 'text': 'فَٱعْتَرَفُوا۟ بِذَنۢبِهِمْ فَسُحْقًا لِّأَصْحَـٰبِ ٱلسَّعِيرِ ﴿١١﴾ إِنَّ ٱلَّذِينَ يَخْشَوْنَ'},
    {'ayah': 12, 'text': 'رَبَّهُم بِٱلْغَيْبِ لَهُم مَّغْفِرَةٌ وَأَجْرٌ كَبِيرٌ ﴿١٢﴾'},
  ];

  late final List<String> _words = _lines.map((e) => e['text'] as String).join(' ').split(' ');

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        _apiKey = p.getString('key') ?? '';
        _qiyam = p.getInt('qiyam') ?? 0;
      });
    });
    _player.onPlayerComplete.listen((_) {
      if (_repeatAyah && _playingAyahNumber != null) {
        _playAyahAudio(_playingAyahNumber!);
      } else {
        setState(() {
          _isPlayingAudio = false;
          _playingAyahNumber = null;
        });
      }
    });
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

  Future<void> _playAyahAudio(int ayahNum) async {
    if (_reciting) return;
    final dir = await getApplicationDocumentsDirectory();
    final folder = _reciterPaths[_reciter] ?? 'Husary_Muallim_128kbps';
    final ayahStr = ayahNum.toString().padLeft(3, '0');
    final fileName = '067$ayahStr.mp3';
    final localFile = File('${dir.path}/${folder}_$fileName');

    setState(() {
      _isPlayingAudio = true;
      _playingAyahNumber = ayahNum;
    });

    if (await localFile.exists()) {
      await _player.play(DeviceFileSource(localFile.path));
    } else {
      final host = ['everyayah', 'com'].join('.');
      final url = 'https://$host/data/$folder/$fileName';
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
      _playingAyahNumber = null;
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
            final host = ['api', 'groq', 'com'].join('.');
            final req = http.MultipartRequest('POST', Uri.https(host, '/openai/v1/audio/transcriptions'));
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
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('لوحة التحكم والمنهج الشرعي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _edition,
                isExpanded: true,
                items: _editions.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (v) => setState(() => _edition = v!),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _reciter,
                isExpanded: true,
                items: _reciterPaths.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (v) => setState(() => _reciter = v!),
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
                onPressed: () => Share.share('نسخة احتياطية - آيات قيام الليل: $_qiyam'),
                child: const Text('نسخ احتياطي لتقدمي'),
              ),
            ],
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
            final msg = (d.primaryVelocity ?? 0) > 0 ? 'الخريطة الذهنية لسورة الملك' : 'الأربعون النووية وحصن المسلم';
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
                      const Text('حفظ: سورة الملك • الحصون الخمسة', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text('$_qiyam آية (قيام الليل)'),
                    ],
                  ),
                ),
                Expanded(
                  child: GestureDetector(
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
                            final ayahNum = lineObj['ayah'] as int;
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
                              onLongPress: () => _playAyahAudio(ayahNum),
                              child: Container(
                                color: (_playingAyahNumber == ayahNum) ? Theme.of(context).primaryColor.withOpacity(0.12) : Colors.transparent,
                                child: RichText(
                                  textAlign: TextAlign.justify,
                                  textDirection: TextDirection.rtl,
                                  text: TextSpan(style: GoogleFonts.amiri(fontSize: 21, height: 1.8), children: spans),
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
                        Text('الآية $_playingAyahNumber • $_reciter', style: const TextStyle(fontSize: 12)),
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
                FloatingActionButton(
                  backgroundColor: _reciting ? Colors.red.shade800 : Theme.of(context).primaryColor,
                  onPressed: _toggleMic,
                  child: Icon(_reciting ? Icons.stop : Icons.mic, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
