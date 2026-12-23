import 'package:material_ui/material_ui.dart';
import '../../core/gold_rates.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../services/billing_service.dart';
import '../../services/locale_service.dart';
import '../../services/pocketbase_service.dart';
import '../../services/theme_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ad_banner.dart';
import '../account/account_backup_screen.dart';
import '../bill_check/bill_check_screen.dart';
import '../chat/chat_screen.dart';
import '../compare/compare_screen.dart';
import '../pro/pro_screen.dart';
import '../rates/rates_screen.dart';
import '../shops/shops_map_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PakistanRates? _rate;
  bool _loadingRate = false;

  @override
  void initState() {
    super.initState();
    _loadRate();
  }

  Future<void> _loadRate() async {
    setState(() => _loadingRate = true);
    final r = await PocketBaseService.instance.fetchPakistanRates();
    if (mounted) {
      setState(() {
        if (r != null) _rate = r;
        _loadingRate = false;
      });
    }
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String sub,
    required Widget page,
    Color? accent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tint = accent ?? scheme.primary;
    return Card(
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: tint),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(sub),
        trailing: Icon(
          Icons.chevron_right,
          color: scheme.onSurfaceVariant,
        ),
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      ),
    );
  }

  Widget _ratePill(String label, String value) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppColors.goldLight.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.goldLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final pb = PocketBaseService.instance;
    final billing = BillingService.instance;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final r = _rate;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          IconButton(
            tooltip: s.themeToggleTooltip,
            onPressed: () =>
                ThemeService.instance.toggleFromBrightness(theme.brightness),
            icon: Icon(
              theme.brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          TextButton.icon(
            onPressed: () => LocaleService.instance.toggle(),
            icon: const Icon(Icons.translate, size: 18),
            label: Text(s.languageToggleLabel),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable:
                  Listenable.merge([pb.authNotifier, billing.isProNotifier]),
              builder: (context, _) {
                final email = pb.userEmail;
                final userName = pb.userName;
                final avatarUrl = pb.userAvatarUrl;
                final displayUser =
                    (userName != null && userName.isNotEmpty)
                        ? userName
                        : (email ?? '');
                final sourceTag = r == null
                    ? ''
                    : r.fromCache
                        ? s.rateCachedTag
                        : r.source == 'pocketbase'
                            ? s.ratePbTag
                            : s.rateLiveTag;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    if (pb.signedIn && displayUser.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: scheme.primaryContainer,
                              backgroundImage: avatarUrl != null
                                  ? NetworkImage(avatarUrl.toString())
                                  : null,
                              child: avatarUrl == null
                                  ? Icon(
                                      Icons.person_outline,
                                      size: 20,
                                      color: scheme.primary,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s.greetingWithName(displayUser),
                                style: theme.textTheme.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Branded live rates hero card
                    Container(
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.maroon.withValues(alpha: 0.25),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RatesScreen(initialRates: r),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const Icon(
                                    Icons.currency_exchange,
                                    color: AppColors.goldLight,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      s.pakistanRatesTitle,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: s.refresh,
                                    color: AppColors.goldLight,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _loadingRate ? null : _loadRate,
                                    icon: _loadingRate
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.goldLight,
                                            ),
                                          )
                                        : const Icon(Icons.refresh),
                                  ),
                                ]),
                                const SizedBox(height: 10),
                                if (r == null)
                                  Text(
                                    s.rateUnavailable,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                    ),
                                  )
                                else ...[
                                  Row(children: [
                                    _ratePill('24K', s.rs(r.perTola(Karat.k24))),
                                    _ratePill('22K', s.rs(r.perTola(Karat.k22))),
                                    _ratePill('21K', s.rs(r.perTola(Karat.k21))),
                                    _ratePill('18K', s.rs(r.perTola(Karat.k18))),
                                  ]),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        sourceTag,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                          fontSize: 11,
                                        ),
                                      ),
                                      Flexible(
                                        child: Text(
                                          s.viewAllRates,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.goldLight,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline,
                                            decorationColor:
                                                AppColors.goldLight,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        s.quickActionsHeading,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    _tile(
                      context,
                      icon: Icons.receipt_long,
                      title: s.checkBillTitle,
                      sub: s.checkBillSub,
                      page: const BillCheckScreen(),
                    ),
                    _tile(
                      context,
                      icon: Icons.compare_arrows,
                      title: s.compareShopsTitle,
                      sub: s.compareShopsSub,
                      page: const CompareScreen(),
                      accent: AppColors.goldDark,
                    ),
                    _tile(
                      context,
                      icon: Icons.map_outlined,
                      title: s.shopsMapTitle,
                      sub: s.shopsMapSub,
                      page: const ShopsMapScreen(),
                    ),
                    _tile(
                      context,
                      icon: Icons.chat_bubble_outline,
                      title: s.askAssistantTitle,
                      sub: s.askAssistantSub,
                      page: const ChatScreen(),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        s.accountSectionHeading,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    _tile(
                      context,
                      icon: Icons.cloud_upload_outlined,
                      title: s.accountBackupTitle,
                      sub: pb.signedIn && displayUser.isNotEmpty
                          ? s.accountBackupSubSignedIn(displayUser)
                          : s.accountBackupSubSignedOut,
                      page: const AccountBackupScreen(),
                    ),
                    _tile(
                      context,
                      icon: billing.isPro
                          ? Icons.workspace_premium
                          : Icons.remove_circle_outline,
                      title: s.removeAdsTitle,
                      sub: billing.isPro ? s.proActiveSub : s.removeAdsSub,
                      page: const ProScreen(),
                      accent: AppColors.goldDark,
                    ),
                  ],
                );
              },
            ),
          ),
          const AdBanner(),
        ],
      ),
    );
  }
}
