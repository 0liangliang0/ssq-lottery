import 'package:flutter/material.dart';
import 'services/settings_store.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const SSQApp());
}

class SSQApp extends StatefulWidget {
  const SSQApp({Key? key}) : super(key: key);

  @override
  State<SSQApp> createState() => _SSQAppState();
}

class _SSQAppState extends State<SSQApp> {
  final SettingsStore _settingsStore = SettingsStore();
  AppSettings _settings = AppSettings(theme: 'system', splashVideo: true);
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _settingsStore.load();
    if (mounted) setState(() { _settings = s; _ready = true; });
  }

  /// 供子页面更新设置
  Future<void> updateSettings(AppSettings newSettings) async {
    await _settingsStore.save(newSettings);
    if (mounted) setState(() => _settings = newSettings);
  }

  ThemeMode get _themeMode {
    if (_settings.theme == 'light') return ThemeMode.light;
    if (_settings.theme == 'dark') return ThemeMode.dark;
    return ThemeMode.system;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '双色球选号助手',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        primarySwatch: Colors.red,
        primaryColor: const Color(0xFFC62828),
        scaffoldBackgroundColor: const Color(0xFFF5F5F5),
        fontFamily: 'System',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFC62828),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        useMaterial3: false,
      ),
      darkTheme: ThemeData(
        primarySwatch: Colors.red,
        primaryColor: const Color(0xFFC62828),
        scaffoldBackgroundColor: const Color(0xFF121212),
        fontFamily: 'System',
        brightness: Brightness.dark,
        cardTheme: CardTheme(color: const Color(0xFF1E1E1E)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF8E0000),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        useMaterial3: false,
      ),
      home: _ready
          ? HomeScreen(
              settings: _settings,
              onSettingsChanged: updateSettings,
            )
          : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}
