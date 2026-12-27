import 'package:material_ui/material_ui.dart';
import '../../core/gold_rates.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../services/billing_service.dart';
import '../../services/locale_service.dart';
import '../../services/pocketbase_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/brand_logo.dart';
import 'rates_hero.dart';
import '../../models/bill.dart';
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
  Karat? _selection;
  bool _loadingRate = false;
  SavedBill? _recent;

  Future<void> _loadRecent() async {
    final bills = await PocketBaseService.instance.billRepository.all();
    if (mounted) setState(() => _recent = bills.firstOrNull);
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) await _loadRecent();
  }

  @override
  void initState() {
    super.initState();
    _loadRate();
    _loadRecent();
  }

  Future<void> _loadRate() async {
    if (_loadingRate) return;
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
        onTap: () => _open(page),
      ),
    );
  }

  Widget _action(String title, IconData icon, Color tint, Widget page) {
    final theme = Theme.of(context);
    return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: () => _open(page),
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  color: tint.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14)),
                              child: Icon(icon, color: tint)),
                          Icon(Icons.arrow_outward_rounded,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: .55),
                              size: 18)
                        ]),
                    const SizedBox(height: 14),
                    Text(title, style: theme.textTheme.titleSmall),
                  ],
                ))));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final pb = PocketBaseService.instance;
    final billing = BillingService.instance;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final recent = _recent;
    Widget heading(String text) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(2, 20, 0, 12),
          child: Text(text, style: theme.textTheme.titleMedium),
        );
    return ListenableBuilder(
      listenable: Listenable.merge(
          [pb.authNotifier, pb.profileRevision, billing.isProNotifier]),
      builder: (context, _) {
        final name =
            (pb.userName ?? '').isEmpty ? pb.userEmail ?? '' : pb.userName!;
        final avatar = pb.userAvatarUrl;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(children: [
              const BrandLogo(size: 32),
              const SizedBox(width: 8),
              Expanded(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(s.appTitle))),
            ]),
            actions: [
              IconButton(
                  tooltip: s.themeToggleTooltip,
                  onPressed: () => ThemeService.instance
                      .toggleFromBrightness(theme.brightness),
                  icon: Icon(dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined)),
              TextButton(
                  onPressed: () => LocaleService.instance.toggle(),
                  child: Text(s.languageToggleLabel)),
            ],
          ),
          body: Column(children: [
            Expanded(
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: RefreshIndicator(
                          onRefresh: () async {
                            await _loadRecent();
                            if (mounted) await _loadRate();
                          },
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
                            children: [
                              if (pb.signedIn)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: () =>
                                          _open(const AccountBackupScreen()),
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 4),
                                          child: Row(children: [
                                            CircleAvatar(
                                                radius: 21,
                                                foregroundImage: avatar == null
                                                    ? null
                                                    : NetworkImage(
                                                        avatar.toString()),
                                                onForegroundImageError:
                                                    avatar == null
                                                        ? null
                                                        : (_, __) {},
                                                child: const Icon(
                                                    Icons.person_outline)),
                                            const SizedBox(width: 12),
                                            Expanded(
                                                child: Text(
                                                    s.greetingWithName(name),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme.textTheme
                                                        .titleMedium)),
                                            const Icon(Icons.chevron_right),
                                          ])),
                                    )),
                              RatesHero(
                                  rate: _rate,
                                  selected: _selection ?? Karat.k24,
                                  onSelect: (k) =>
                                      setState(() => _selection = k),
                                  loading: _loadingRate,
                                  onRefresh: _loadRate,
                                  onOpen: () =>
                                      _open(RatesScreen(initialRates: _rate))),
                              heading(s.quickActionsHeading),
                              Table(
                                  columnWidths: const {1: FixedColumnWidth(12)},
                                  defaultVerticalAlignment:
                                      TableCellVerticalAlignment
                                          .intrinsicHeight,
                                  children: [
                                    TableRow(children: [
                                      _action(
                                          s.checkBillTitle,
                                          Icons.receipt_long_outlined,
                                          scheme.primary,
                                          BillCheckScreen(
                                              initialKarat:
                                                  _selection ?? Karat.k22,
                                              initialSnapshot: _rate)),
                                      const SizedBox(),
                                      _action(
                                          s.compareShopsTitle,
                                          Icons.balance_outlined,
                                          scheme.secondary,
                                          const CompareScreen()),
                                    ]),
                                    const TableRow(children: [
                                      SizedBox(height: 12),
                                      SizedBox(),
                                      SizedBox()
                                    ]),
                                    TableRow(children: [
                                      _action(
                                          s.shopsMapTitle,
                                          Icons.map_outlined,
                                          dark
                                              ? const Color(0xff87d6c7)
                                              : const Color(0xff17665e),
                                          const ShopsMapScreen()),
                                      const SizedBox(),
                                      _action(
                                          s.askAssistantTitle,
                                          Icons.auto_awesome_outlined,
                                          dark
                                              ? const Color(0xffccb5ff)
                                              : const Color(0xff67509b),
                                          const ChatScreen()),
                                    ]),
                                  ]),
                              if (recent != null) ...[
                                heading(s.savedTitle),
                                _tile(context,
                                    icon: Icons.history,
                                    title: recent.shopName,
                                    sub:
                                        '${recent.karat}K · ${s.money(recent.total)}',
                                    page: BillCheckScreen(bill: recent)),
                              ],
                              heading(s.accountSectionHeading),
                              _tile(context,
                                  icon: Icons.person_outline_rounded,
                                  title: s.accountBackupTitle,
                                  sub: pb.signedIn
                                      ? s.accountBackupSubSignedIn(name)
                                      : s.accountBackupSubSignedOut,
                                  page: const AccountBackupScreen()),
                              _tile(context,
                                  icon: billing.isPro
                                      ? Icons.workspace_premium
                                      : Icons.remove_circle_outline,
                                  title: s.removeAdsTitle,
                                  sub: billing.isPro
                                      ? s.proActiveSub
                                      : s.removeAdsSub,
                                  page: const ProScreen(),
                                  accent: scheme.secondary),
                            ],
                          ),
                        )))),
            const AdBanner(),
          ]),
        );
      },
    );
  }
}
