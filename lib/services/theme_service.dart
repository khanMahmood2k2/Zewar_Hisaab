import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the user's preferred theme mode (system / light / dark).
class ThemeService {
  ThemeService._();
  static final instance = ThemeService._();

  static const _prefKey = 'app_theme_mode';

  final ValueNotifier<ThemeMode> modeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  ThemeMode get mode => modeNotifier.value;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    modeNotifier.value = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode next) async {
    modeNotifier.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, next.name);
  }

  /// Cycles light ↔ dark based on the currently resolved brightness.
  Future<void> toggleFromBrightness(Brightness current) {
    return setMode(
      current == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}
