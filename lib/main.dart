import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'mushaf_screen.dart';
import 'recitation_screen.dart';
import 'wird_and_library_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WakelockPlus.enable();
  runApp(const HifzWahyTarteelApp());
}

class HifzWahyTarteelApp extends StatefulWidget {
  const HifzWahyTarteelApp({super.key});
  @override
  State<HifzWahyTarteelApp> createState() => _HifzWahyTarteelAppState();
}

class _HifzWahyTarteelAppState extends State<HifzWahyTarteelApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme(bool isDark) {
    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مصحف وحي وترتيل',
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
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFAF6EE),
        primaryColor: const Color(0xFF0F4C3A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F4C3A),
          background: const Color(0xFFFAF6EE),
        ),
        textTheme: GoogleFonts.amiriTextTheme(),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121514),
        primaryColor: const Color(0xFF1B7A5E),
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.dark,
          seedColor: const Color(0xFF1B7A5E),
          background: const Color(0xFF121514),
        ),
        textTheme: GoogleFonts.amiriTextTheme(ThemeData.dark().textTheme),
        useMaterial3: true,
      ),
      home: MainShell(onThemeChanged: _toggleTheme),
    );
  }
}

class MainShell extends StatefulWidget {
  final Function(bool) onThemeChanged;
  const MainShell({super.key, required this.onThemeChanged});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  int _activePage = 1;
  String _activeEdition = 'مصحف المدينة النبوية (حفص - الأساسي)';

  void _jumpToPage(int page) {
    setState(() {
      _activePage = page;
      _selectedIndex = 0;
    });
  }

  void _changeEdition(String edition) {
    setState(() {
      _activeEdition = edition;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      MushafWahyScreen(
        initialPage: _activePage,
        edition: _activeEdition,
        onPageChanged: (p) => _activePage = p,
        onStartReciteFromPage: (p) {
          setState(() {
            _activePage = p;
            _selectedIndex = 1;
          });
        },
        onThemeChanged: widget.onThemeChanged,
      ),
      RecitationTarteelScreen(
        page: _activePage,
        edition: _activeEdition,
        onJumpToPage: _jumpToPage,
      ),
      WirdAndMasteryScreen(onJumpToPage: _jumpToPage),
      LibraryAndBooksScreen(
        currentEdition: _activeEdition,
        onEditionSelected: _changeEdition,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        height: 65,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'المصحف (وحي)',
          ),
          NavigationDestination(
            icon: Icon(Icons.mic_none),
            selectedIcon: Icon(Icons.mic),
            label: 'التسميع (ترتيل)',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            selectedIcon: Icon(Icons.track_changes),
            label: 'وردي وإتقاني',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_library_outlined),
            selectedIcon: Icon(Icons.local_library),
            label: 'المكتبة',
          ),
        ],
      ),
    );
  }
}
