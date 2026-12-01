/**
 * 应用设置存储（主题、启动视频开关）
 */
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  final String theme; // light / dark / system
  final bool splashVideo;

  AppSettings({required this.theme, required this.splashVideo});

  AppSettings copyWith({String? theme, bool? splashVideo}) {
    return AppSettings(
      theme: theme ?? this.theme,
      splashVideo: splashVideo ?? this.splashVideo,
    );
  }
}

class SettingsStore {
  static const _keyTheme = 'ssq_theme';
  static const _keySplash = 'ssq_splash';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      theme: prefs.getString(_keyTheme) ?? 'system',
      splashVideo: prefs.getBool(_keySplash) ?? true,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTheme, settings.theme);
    await prefs.setBool(_keySplash, settings.splashVideo);
  }
}
