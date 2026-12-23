import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the app's language preference (English / Urdu) and persists it locally.
class LocaleService {
  LocaleService._();
  static final instance = LocaleService._();

  static const _prefKey = 'app_locale';
  static const supportedLocales = [Locale('en'), Locale('ur')];

  final ValueNotifier<Locale> localeNotifier =
      ValueNotifier<Locale>(const Locale('en'));

  Locale get locale => localeNotifier.value;
  bool get isUrdu => locale.languageCode == 'ur';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefKey);
    if (code == 'ur' || code == 'en') {
      localeNotifier.value = Locale(code!);
    }
  }

  Future<void> setLocale(Locale next) async {
    localeNotifier.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, next.languageCode);
  }

  Future<void> toggle() =>
      setLocale(isUrdu ? const Locale('en') : const Locale('ur'));
}
