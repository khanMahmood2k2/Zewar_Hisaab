import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/units.dart';
import '../../data/bill_repository.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../services/pocketbase_service.dart';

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
