import 'package:material_ui/material_ui.dart';
import 'features/splash/splash_screen.dart';
import 'l10n/app_strings.dart';
import 'services/locale_service.dart';
import 'services/theme_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load locale and theme before the first frame so there is no flash.
  await Future.wait([
    LocaleService.instance.init(),
    ThemeService.instance.init(),
  ]);
  runApp(const ZewarApp());
}

class ZewarApp extends StatelessWidget {
  const ZewarApp({super.key, this.home});

  /// Optional override used by widget tests to skip the splash timer.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocaleService.instance.localeNotifier,
        ThemeService.instance.modeNotifier,
      ]),
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (ctx) => AppStrings.of(ctx).appTitle,
        debugShowCheckedModeBanner: false,
        locale: LocaleService.instance.locale,
        supportedLocales: LocaleService.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: ThemeService.instance.mode,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: home ?? const SplashScreen(),
      ),
    );
  }
}
