import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/units.dart';
import '../../data/bill_repository.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../models/scanned_bill_data.dart';
import '../../services/bill_scan_service.dart';
import '../../services/pocketbase_service.dart';
import '../../theme/app_colors.dart';

class BillCheckScreen extends StatefulWidget {
  const BillCheckScreen({super.key});
  @override
  State<BillCheckScreen> createState() => _BillCheckScreenState();
}

class _BillCheckScreenState extends State<BillCheckScreen> {
  final _shopName = TextEditingController();
  final _tola = TextEditingController(text: '1');
  final _masha = TextEditingController(text: '0');
  final _ratti = TextEditingController(text: '0');
  final _rate = TextEditingController();
  final _making = TextEditingController(text: '10');
  final _wastage = TextEditingController(text: '0');
  final _stones = TextEditingController(text: '0');
  final _shop = TextEditingController();
  Karat _karat = Karat.k22;
  BillResult? _result;
  bool _fetchingRate = false;
  GoldRateSnapshot? _rateSnapshot;
  bool _rateFetchFailed = false;
  String? _scanNote;
  bool _scanSucceeded = false;

  @override
  void initState() {
    super.initState();
    _fetchRate(silent: true);
  }

  @override
  void dispose() {
    for (final c in [
      _shopName,
      _tola,
      _masha,
      _ratti,
      _rate,
      _making,
      _wastage,
      _stones,
      _shop,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _n(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  Future<void> _fetchRate({bool silent = false}) async {
    setState(() {
      _fetchingRate = true;
      if (!silent) _rateFetchFailed = false;
    });
    final snapshot = await PocketBaseService.instance.fetchOrCachedRate24k();
    if (!mounted) return;
    setState(() {
      _fetchingRate = false;
      if (snapshot != null) {
        _rateSnapshot = snapshot;
        _rateFetchFailed = false;
        if (!silent || _rate.text.trim().isEmpty) {
          _rate.text = snapshot.rate24k.round().toString();
        }
      } else if (!silent) {
        _rateFetchFailed = true;
      }
    });
  }

  Future<void> _scanBill() async {
    final s = AppStrings.of(context);
    try {
      final scanned = await BillScanService.instance.pickAndScan(context);
      if (scanned == null || !mounted) return;
      _applyScan(scanned);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.scanSuccessBanner)),
      );
    } on BillScanException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _applyScan(ScannedBillData d) {
    if (d.shopName != null) _shopName.text = d.shopName!;
    final weight = d.resolvedWeight;
    if (weight != null) {
      _tola.text = _fmtNum(weight.tola);
      _masha.text = _fmtNum(weight.masha);
      _ratti.text = _fmtNum(weight.ratti);
    }
    if (d.karat != null) _karat = d.karat!;
    if (d.ratePerTola24k != null) {
      _rate.text = d.ratePerTola24k!.round().toString();
    }
    final makingPct = d.resolvedMakingPercent(
      fallbackGrams: Units.toGrams(
        tola: _n(_tola),
        masha: _n(_masha),
        ratti: _n(_ratti),
      ),
      fallbackKarat: _karat,
      fallbackRate24k: _n(_rate),
    );
    if (makingPct != null) _making.text = _fmtNum(makingPct);
    if (d.wastagePercent != null) _wastage.text = _fmtNum(d.wastagePercent!);
    if (d.stonesCost != null) _stones.text = d.stonesCost!.round().toString();
    if (d.shopTotal != null) _shop.text = d.shopTotal!.round().toString();

    _scanSucceeded = true;
    _scanNote = d.notes;
    _calculate();
  }

  void _calculate() {
    final grams = Units.toGrams(
      tola: _n(_tola),
      masha: _n(_masha),
      ratti: _n(_ratti),
    );
    setState(() {
      _result = BillCalculator.check(BillInput(
        weightGrams: grams,
        karat: _karat,
        ratePerTola24k: _n(_rate),
        makingPercent: _n(_making),
        wastagePercent: _n(_wastage),
        stonesCost: _n(_stones),
        shopTotal: _shop.text.trim().isEmpty ? null : _n(_shop),
      ));
    });
  }

  Future<void> _save() async {
    final r = _result;
    if (r == null) return;
    final s = AppStrings.of(context);
    final repo = BillRepository();
    var bill = SavedBill(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      shopName: _shopName.text.trim().isEmpty ? s.shop : _shopName.text.trim(),
      weightGrams: Units.toGrams(
        tola: _n(_tola),
        masha: _n(_masha),
        ratti: _n(_ratti),
      ),
      karat: _karat.value,
      total: r.total,
    );

    var backedUp = false;
    if (PocketBaseService.instance.signedIn) {
      try {
        final remoteId = await PocketBaseService.instance.backupSavedBill(bill);
        bill = bill.copyWith(remoteId: remoteId);
        backedUp = true;
      } catch (_) {
        // Keep local copy; user can sync later.
      }
    }

    await repo.add(bill);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(backedUp ? s.savedAndBackedUp : s.savedLocally),
        ),
      );
    }
  }

  Widget _field(String label, TextEditingController c,
          {TextInputType? keyboardType, Widget? suffix, String? helper}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: keyboardType ??
              const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            border: const OutlineInputBorder(),
            suffixIcon: suffix,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final r = _result;
    String? rateHelper;
    if (_rateSnapshot != null) {
      rateHelper = _rateSnapshot!.fromCache
          ? s.savedRateLoaded(_rateSnapshot!.rate24k)
          : s.liveRateLoaded(_rateSnapshot!.rate24k);
    } else if (_rateFetchFailed) {
      rateHelper = s.rateFetchFailed;
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.checkBillTitle)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // Photo / PDF bill scanner card
        Card(
          color: scheme.secondaryContainer,
          margin: const EdgeInsets.only(bottom: 14),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: _scanBill,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.document_scanner_outlined,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.scanBillTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(color: scheme.onSecondaryContainer),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.scanBillSub,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSecondaryContainer),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.upload_file_outlined),
                ],
              ),
            ),
          ),
        ),
        if (_scanSucceeded)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: AppColors.success.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.scanSuccessBanner,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_scanNote != null) ...[
                  const SizedBox(height: 4),
                  Text(_scanNote!, style: const TextStyle(fontSize: 12)),
                ],
              ],
            ),
          ),
        _field(s.shopNameOptional, _shopName, keyboardType: TextInputType.text),
        Row(children: [
          Expanded(child: _field(s.tola, _tola)),
          const SizedBox(width: 8),
          Expanded(child: _field(s.masha, _masha)),
          const SizedBox(width: 8),
          Expanded(child: _field(s.ratti, _ratti)),
        ]),
        DropdownButtonFormField<Karat>(
          initialValue: _karat,
          decoration: InputDecoration(
              labelText: s.karat, border: const OutlineInputBorder()),
          items: [
            for (final k in Karat.values)
              DropdownMenuItem(value: k, child: Text(k.label))
          ],
          onChanged: (k) => setState(() => _karat = k ?? Karat.k22),
        ),
        const SizedBox(height: 12),
        _field(
          s.ratePerTolaLabel,
          _rate,
          helper: rateHelper,
          suffix: IconButton(
            tooltip: s.fetchRateTooltip,
            onPressed: _fetchingRate ? null : () => _fetchRate(silent: false),
            icon: _fetchingRate
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_download_outlined),
          ),
        ),
        _field(s.makingPercentLabel, _making),
        _field(s.wastagePercentLabel, _wastage),
        _field(s.stonesCostLabel, _stones),
        _field(s.shopTotalLabel, _shop),
        FilledButton(onPressed: _calculate, child: Text(s.checkBillButton)),
        if (r != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s.gold}: ${s.rs(r.goldValue)}'),
                    Text('${s.making}: ${s.rs(r.making)}'),
                    Text('${s.wastage}: ${s.rs(r.wastage)}'),
                    Text('${s.stones}: ${s.rs(r.stones)}'),
                    const Divider(),
                    Text('${s.total}: ${s.rs(r.total)}',
                        style: Theme.of(context).textTheme.titleMedium),
                    if (r.gapToShop != null)
                      Text('${s.shopGapLabel}: ${s.rs(r.gapToShop!)}'),
                    const SizedBox(height: 8),
                    OutlinedButton(
                        onPressed: _save, child: Text(s.saveRecordButton)),
                  ]),
            ),
          ),
        ],
      ]),
    );
  }
}
