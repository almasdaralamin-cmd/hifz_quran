import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
  final List<String> _reciters = [
    'محمود خليل الحصري (المعلم - حفص)',
    'محمد صديق المنشاوي (حفص)',
    'الشيخ الدوكالي محمد العالم (قالون)',
  ];
  String _edition = 'مصحف المدينة ١٤٢٩هـ (ينتهي على آية - أساسي)';
  String _reciter = 'محمود خليل الحصري (المعلم - حفص)';
  String _apiKey = '';
  bool _reciting = false;
  bool _tajweed = false;
  int _revealed = 0;
  int _qiyam = 0;
  String? _hint;
  Timer? _silenceTimer;
  Timer? _chunkTimer;
  final AudioRecorder _rec = AudioRecorder();

  final List<String> _lines = [
    'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    'تَبَـٰرَكَ ٱلَّذِى بِيَدِهِ ٱلْمُلْكُ وَهُوَ عَلَىٰ كُلِّ شَىْءٍ قَدِيرٌ ﴿١﴾',
    'ٱلَّذِى خَلَقَ ٱلْمَوْتَ وَٱلْحَيَوٰةَ لِيَبْلُوَكُمْ أَيُّكُمْ أَحْسَنُ عَمَلًا ۚ وَهُوَ',
    'ٱلْعَزِيزُ ٱلْغَفُورُ ﴿٢﴾ ٱلَّذِى خَلَقَ سَبْعَ سَمَـٰوَٰتٍ طِبَاقًا ۖ مَّا تَرَىٰ',
    'فِى خَلْقِ ٱلرَّحْمَـٰنِ مِن تَفَـٰوُتٍ ۖ فَٱرْجِعِ ٱلْبَصَرَ هَلْ تَرَىٰ مِن فُطُورٍ ﴿٣﴾',
    'ثُمَّ ٱرْجِعِ ٱلْبَصَرَ كَرَّتَيْنِ يَنقَلِبْ إِلَيْكَ ٱلْبَصَرُ خَاسِئًا وَهُوَ حَسِيرٌ ﴿٤﴾',
    'وَلَقَدْ زَيَّنَّا ٱلسَّمَآءَ ٱلدُّنْيَا بِمَصَـٰبِيحَ وَجَعَلْنَـٰهَا رُجُومًا لِّلشَّيَـٰطِينِ ۖ',
    'وَأَعْتَدْنَا لَهُمْ عَذَابَ ٱلسَّعِيرِ ﴿٥﴾ وَلِلَّذِينَ كَفَرُوا۟ بِرَبِّهِمْ عَذَابُ',
    'جَهَنَّمَ ۖ وَبِئْسَ ٱلْمَصِيرُ ﴿٦﴾ إِذَآ أُلْقُوا۟ فِيهَا سَمِعُوا۟ لَهَا شَهِيقًا وَهِىَ',
    'تَفُورُ ﴿٧﴾ تَكَادُ تَمَيَّزُ مِنَ ٱلْغَيْظِ ۖ كُلَّمَآ أُلْقِىَ فِيهَا فَوْجٌ سَأَلَهُمْ',
    'خَزَنَتُهَآ أَلَمْ يَأْتِكُمْ نَذِيرٌ ﴿٨﴾ قَالُوا۟ بَلَىٰ قَدْ جَآءَنَا نَذِيرٌ فَكَذَّبْنَا',
    'وَقُلْنَا مَا نَزَّلَ ٱللَّهُ مِن شَىْءٍ إِنْ أَنتُمْ إِلَّا فِى ضَلَـٰلٍ كَبِيرٍ ﴿٩﴾',
    'وَقَالُوا۟ لَوْ كُنَّا نَسْمَعُ أَوْ نَعْقِلُ مَا كُنَّا فِىٓ أَصْحَـٰبِ ٱلسَّعِيرِ ﴿١٠﴾',
    'فَٱعْتَرَفُوا۟ بِذَنۢبِهِمْ فَسُحْقًا لِّأَصْحَـٰبِ ٱلسَّعِيرِ ﴿١١﴾ إِنَّ ٱلَّذِينَ يَخْشَوْنَ',
    'رَبَّهُم بِٱلْغَيْبِ لَهُم مَّغْفِرَةٌ وَأَجْرٌ كَبِيرٌ ﴿١٢﴾',
  ];

  late final List<String> _words = _lines.join(' ').split(' ');

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        _apiKey = p.getString('key') ?? '';
        _qiyam = p.getInt('qiyam') ?? 0;
      });
    });
  }
  Future<void> _toggleMic() async {
    if (_reciting) {
      _silenceTimer?.cancel();
      _chunkTimer?.cancel();
      await _rec.stop();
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
    });
    _loopRecord();
  }

  Future<void> _loopRecord() async {
    if (!_reciting) return;
    _silenceTimer?.cancel();
    _silenceTimer = Timer(const Duration(seconds: 4), () {
      if (_reciting && _revealed < _words.length) setState(() => _hint = _words[_revealed]);
    });
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/t_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(const RecordConfig(), path: path);
    _chunkTimer = Timer(const Duration(seconds: 3), () async {
      if (!_reciting) return;
      final p = await _rec.stop();
      if (p != null) {
        final f = File(p);
        if (_apiKey.isEmpty) {
          setState(() {
            _hint = null;
            _revealed = (_revealed + 3).clamp(0, _words.length);
            _qiyam++;
          });
        } else {
          try {
            final req = http.MultipartRequest('POST', Uri.parse('https://groq.com'));
            req.headers['Authorization'] = 'Bearer $_apiKey';
            req.fields['model'] = 'whisper-large-v3';
            req.fields['language'] = 'ar';
            req.files.add(await http.MultipartFile.fromPath('file', p));
            final res = await req.send();
            if (res.statusCode == 200) {
              final txt = (jsonDecode(await res.stream.bytesToString())['text'] ?? '').toString().trim();
              if (txt.isNotEmpty) {
                setState(() {
                  _hint = null;
                  _revealed = (_revealed + txt.split(' ').length).clamp(0, _words.length);
                  _qiyam++;
                });
              }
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
                items: _reciters.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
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
                    }),
                    onDoubleTap: () => setState(() => _reciting = false),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 390,
                        child: Column(
                          children: _lines.map((line) {
                            final ws = line.split(' ');
                            final spans = ws.map((w) {
                              final show = !_reciting || idx < _revealed;
                              idx++;
                              return TextSpan(
                                text: '$w ',
                                style: TextStyle(color: show ? (_tajweed && w.contains('ّ') ? Colors.orange.shade800 : baseColor) : Colors.transparent),
                              );
                            }).toList();
                            return GestureDetector(
                              onLongPress: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تلاوة: $_reciter'))),
                              child: RichText(
                                textAlign: TextAlign.justify,
                                textDirection: TextDirection.rtl,
                                text: TextSpan(style: GoogleFonts.amiri(fontSize: 21, height: 1.8), children: spans),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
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
