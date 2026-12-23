import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../services/ad_service.dart';
import '../../services/billing_service.dart';
import '../../services/pocketbase_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/brand_logo.dart';
import '../auth/auth_screen.dart';
import '../home/home_screen.dart';

/// Branded splash screen shown on app launch.
///
/// Waits for service initialization (PocketBase auth restore, billing, ads)
/// and a brief brand display, then routes to [HomeScreen] if already signed
/// in or [AuthScreen] otherwise.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.minDisplayDuration = const Duration(milliseconds: 1200),
    this.initializeServices = true,
  });

  final Duration minDisplayDuration;
  final bool initializeServices;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  late final Animation<double> _scale = Tween<double>(begin: 0.88, end: 1.0)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _boot();
  }

  Future<void> _boot() async {
    final tasks = <Future<void>>[
      Future<void>.delayed(widget.minDisplayDuration),
      if (widget.initializeServices) ...[
        PocketBaseService.instance.init(),
        BillingService.instance.init(),
        AdService.instance.init(),
      ],
    ];
    await Future.wait(tasks);
    if (!mounted) return;

    final Widget target = PocketBaseService.instance.signedIn
        ? const HomeScreen()
        : const AuthScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, __, ___) => target,
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandLogo(size: 120),
                      const SizedBox(height: 24),
                      Text(
                        s.appTitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.appTagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.goldLight.withValues(alpha: 0.92),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 36),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.goldLight.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        s.loadingLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
