import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models_and_storage.dart';

class RecitationTarteelScreen extends StatefulWidget {
  final int page;
  final String edition;
  final Function(int) onJumpToPage;

  const RecitationTarteelScreen({
    super.key,
    required this.page,
    required this.edition,
    required this.onJumpToPage,
  });

  @override
  State<RecitationTarteelScreen> createState() => _RecitationTarteelScreenState();
}

class _RecitationTarteelScreenState extends State<RecitationTarteelScreen> {
  late int _activeRecitePage;
  List<QuranWordItem> _words = [];
  bool _loading = true;
  bool _reciting = false;
  int _revealed = 0;
  final Set<int> _wrongIndices = {};
  final Set<int> _hintedIndices = {};
  List<MistakeRecord> _pastMistakes = [];
  String _apiKey = '';

  final AudioRecorder _rec = AudioRecorder();
  Timer? _chunkTimer;

  @override
  void initState() {
    super.initState();
    _activeRecitePage = widget.page;
    _initData();
  }

  @override
  void didUpdateWidget(covariant RecitationTarteelScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page || oldWidget.edition != widget.edition) {
      _stopRecitation();
      _activeRecitePage = widget.page;
      _loadPageWords();
    }
  }

  @override
  void dispose() {
    _stopRecitation();
    _rec.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    final p = await SharedPreferences.getInstance();
    _apiKey = p.getString('key') ?? '';
    await _loadPastMistakes();
    await _loadPageWords();
  }

  Future<void> _loadPastMistakes() async {
    final list = await AppStorage.getMistakes();
    if (mounted) setState(() => _pastMistakes = list);
  }

  String _normalize(String s) {
    return s
        .replaceAll(RegExp(r'[ً-ٰٟۖ-ۭـ﴿﴾٠-٩0-9،؛؟.!«»\(\)\[\]]'), '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'ء')
        .replaceAll('ئ', 'ء')
        .trim();
  }

  bool _isFuzzyMatch(String target, String spoken) {
    final a = _normalize(target);
    final b = _normalize(spoken);
    if (a == b) return true;
    if (a.length >= 4 && b.length >= 4) {
      if (a.startsWith(b.substring(0, 3)) && (a.length - b.length).abs() <= 1) return true;
    }
    return false;
  }

  String _getApiForEdition(String ed) {
    if (ed.contains('قالون')) return 'ar.qaloon';
    if (ed.contains('ورش')) return 'ar.warsh';
    if (ed.contains('الدوري')) return 'ar.doori';
    if (ed.contains('السوسي')) return 'ar.soosi';
    if (ed.contains('شعبة')) return 'ar.shubah';
    return 'quran-uthmani';
  }

  Future<void> _loadPageWords({bool keepReciting = false}) async {
    setState(() => _loading = true);
    final apiEd = _getApiForEdition(widget.edition);
    try {
      final res = await http.get(Uri.parse('https://api.alquran.cloud/v1/page/$_activeRecitePage/$apiEd'));
      if (res.statusCode == 200) {
        final ayahs = jsonDecode(res.body)['data']['ayahs'] as List<dynamic>;
        final List<QuranWordItem> loaded = [];
        for (final a in ayahs) {
          final sNum = a['surah']['number'];
          final sName = a['surah']['name'];
          final aNum = a['numberInSurah'];
          final vKey = '$sNum:$aNum';
          for (final t in (a['text'] ?? '').toString().split(RegExp(r'\s+'))) {
            if (t.isNotEmpty) {
              loaded.add(QuranWordItem(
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
          loaded.add(QuranWordItem(
            text: '﴿$aNum﴾',
            verseKey: vKey,
            surahNumber: sNum,
            surahName: sName,
            ayahNumber: aNum,
            juz: a['juz'] ?? 1,
            isEnd: true,
          ));
        }
        if (mounted) {
          setState(() {
            _words = loaded;
            _revealed = 0;
            _wrongIndices.clear();
            _hintedIndices.clear();
            _loading = false;
          });
          if (keepReciting && _reciting) {
            _recordLoop();
          }
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _giveHint() async {
    while (_revealed < _words.length && _words[_revealed].isEnd) {
      _revealed++;
    }
    if (_revealed < _words.length) {
      final w = _words[_revealed];
      await AppStorage.recordMistake(MistakeRecord(
        verseKey: w.verseKey,
        surahName: w.surahName,
        ayahNumber: w.ayahNumber,
        missedWord: w.text,
        page: _activeRecitePage,
      ));
      setState(() {
        _hintedIndices.add(_revealed);
        _revealed++;
      });
      await _loadPastMistakes();
    }
  }

  Future<void> _saveCurrentPageStats() async {
    if (_revealed > 0) {
      final attempted = _words.take(_revealed).where((w) => !w.isEnd).length;
      final errors = _wrongIndices.length + _hintedIndices.length;
      final correct = (attempted - errors).clamp(0, attempted);
      await AppStorage.updateDailyStats(correctWords: correct, totalAttempted: attempted);
    }
  }

  Future<void> _startRecitation() async {
    final p = await SharedPreferences.getInstance();
    _apiKey = p.getString('key') ?? '';
    if (_apiKey.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أدخل مفتاح Groq API من تبويب (المكتبة) لتفعيل التسميع الصوتي.')),
        );
      }
      return;
    }
    if (!await _rec.hasPermission()) return;

    setState(() {
      _reciting = true;
      _revealed = 0;
      _wrongIndices.clear();
      _hintedIndices.clear();
    });
    _recordLoop();
  }

  Future<void> _stopRecitation() async {
    _chunkTimer?.cancel();
    if (await _rec.isRecording()) {
      final path = await _rec.stop();
      if (path != null && File(path).existsSync()) File(path).deleteSync();
    }
    await _saveCurrentPageStats();
    if (mounted) setState(() => _reciting = false);
  }

  Future<void> _recordLoop() async {
    if (!_reciting) return;
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/tr_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(const RecordConfig(), path: path);

    _chunkTimer = Timer(const Duration(milliseconds: 3000), () async {
      String? filePath;
      if (await _rec.isRecording()) filePath = await _rec.stop();
      if (filePath != null && _reciting) {
        final f = File(filePath);
        try {
          final req = http.MultipartRequest(
            'POST',
            Uri.https('api.groq.com', '/openai/v1/audio/transcriptions'),
          );
          req.headers['Authorization'] = 'Bearer ${_apiKey.trim()}';
          req.fields['model'] = 'whisper-large-v3';
          req.fields['language'] = 'ar';
          req.fields['prompt'] = _words.skip(_revealed).where((w) => !w.isEnd).take(12).map((w) => w.text).join(' ');
          req.files.add(await http.MultipartFile.fromPath('file', filePath));

          final res = await req.send();
          if (res.statusCode == 200 && mounted && _reciting) {
            final text = (jsonDecode(await res.stream.bytesToString())['text'] ?? '').toString();
            final spokenList = text.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();

            for (final spoken in spokenList) {
              while (_revealed < _words.length && _words[_revealed].isEnd) {
                _revealed++;
              }
              if (_revealed >= _words.length) break;

              final targetWord = _words[_revealed];
              if (_isFuzzyMatch(targetWord.text, spoken)) {
                setState(() => _revealed++);
              } else if (_revealed + 1 < _words.length &&
                  !_words[_revealed + 1].isEnd &&
                  _isFuzzyMatch(_words[_revealed + 1].text, spoken)) {
                await AppStorage.recordMistake(MistakeRecord(
                  verseKey: targetWord.verseKey,
                  surahName: targetWord.surahName,
                  ayahNumber: targetWord.ayahNumber,
                  missedWord: targetWord.text,
                  page: _activeRecitePage,
                ));
                setState(() {
                  _wrongIndices.add(_revealed);
                  _revealed += 2;
                });
              } else {
                await AppStorage.recordMistake(MistakeRecord(
                  verseKey: targetWord.verseKey,
                  surahName: targetWord.surahName,
                  ayahNumber: targetWord.ayahNumber,
                  missedWord: targetWord.text,
                  page: _activeRecitePage,
                ));
                setState(() {
                  _wrongIndices.add(_revealed);
                  _revealed++;
                });
              }
            }
            await _loadPastMistakes();
          }
        } catch (_) {}
        if (f.existsSync()) f.deleteSync();
      }

      if (_reciting && _revealed < _words.length) {
        _recordLoop();
      } else if (_reciting && _activeRecitePage < 604) {
        // الانتقال التلقائي للصفحة التالية عند إتمام الصفحة الحالية
        await _saveCurrentPageStats();
        _activeRecitePage++;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('أحسنت! تم الانتقال تلقائياً إلى صفحة $_activeRecitePage'),
            ),
          );
        }
        await _loadPageWords(keepReciting: true);
      } else if (_reciting) {
        _stopRecitation();
      }
    });
  }

  void _showForgetfulnessReport() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('تقرير مواضع النسيان والتردد (اختبار الحفظ)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('الكلمات التي أخطأت فيها أو طلبت تلميحاً لها أثناء التسميع:', style: TextStyle(fontSize: 13)),
              const Divider(),
              Expanded(
                child: _pastMistakes.isEmpty
                    ? const Center(child: Text('ما شاء الله! لا توجد أخطاء مسجلة حالياً.'))
                    : ListView.builder(
                        itemCount: _pastMistakes.length,
                        itemBuilder: (_, i) {
                          final m = _pastMistakes[i];
                          return ListTile(
                            leading: CircleAvatar(child: Text('${m.count}x')),
                            title: Text('كلمة: ${m.missedWord}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('${m.surahName} - آية ${m.ayahNumber} (صفحة ${m.page})'),
                            trailing: Wrap(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.menu_book, color: Colors.teal),
                                  tooltip: 'انتقال للصفحة',
                                  onPressed: () {
                                    Navigator.pop(c);
                                    widget.onJumpToPage(m.page);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                                  tooltip: 'تم إتقانها',
                                  onPressed: () async {
                                    await AppStorage.clearMistake(m.verseKey, m.missedWord);
                                    await _loadPastMistakes();
                                    if (mounted) Navigator.pop(c);
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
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

    return Scaffold(
      appBar: AppBar(
        title: Text('التسميع الذكي • صفحة $_activeRecitePage'),
        actions: [
          Badge(
            label: Text('${_pastMistakes.length}'),
            child: IconButton(
              icon: const Icon(Icons.psychology_alt),
              tooltip: 'مواضع النسيان',
              onPressed: _showForgetfulnessReport,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_reciting ? 'استمر بالقراءة (ينتقل تلقائياً للصفحة التالية)' : 'اضغط الميكروفون وابدأ التسميع غيباً'),
                        TextButton.icon(
                          onPressed: _reciting ? _giveHint : null,
                          icon: const Icon(Icons.lightbulb_outline),
                          label: const Text('تلميح'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Wrap(
                        direction: Axis.horizontal,
                        textDirection: TextDirection.rtl,
                        spacing: 6,
                        runSpacing: 8,
                        children: List.generate(_words.length, (i) {
                          final w = _words[i];
                          final visible = !_reciting || i < _revealed || w.isEnd;
                          Color color = baseColor;
                          if (_wrongIndices.contains(i)) {
                            color = Colors.red.shade700;
                          } else if (_hintedIndices.contains(i)) {
                            color = Colors.amber.shade800;
                          } else if (w.isEnd) {
                            color = Theme.of(context).primaryColor;
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: !visible ? Colors.grey.withOpacity(0.15) : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              w.text,
                              style: GoogleFonts.amiri(
                                fontSize: 22,
                                color: visible ? color : Colors.transparent,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _showForgetfulnessReport,
                        icon: const Icon(Icons.error_outline, color: Colors.red),
                        label: Text('إيه اللي ناسيه؟ (${_pastMistakes.length})'),
                      ),
                      FloatingActionButton.extended(
                        backgroundColor: _reciting ? Colors.red : Theme.of(context).primaryColor,
                        onPressed: _reciting ? _stopRecitation : _startRecitation,
                        icon: Icon(_reciting ? Icons.stop : Icons.mic, color: Colors.white),
                        label: Text(_reciting ? 'إنهاء وحفظ الإتقان' : 'ابدأ التسميع',
                            style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
