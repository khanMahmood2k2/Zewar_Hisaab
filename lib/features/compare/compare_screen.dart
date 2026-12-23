import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../services/pocketbase_service.dart';

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final _tola = TextEditingController(text: '1');
  final _masha = TextEditingController(text: '0');
  final _ratti = TextEditingController(text: '0');
  Karat _karat = Karat.k22;

  final _nameA = TextEditingController();
  final _rateA = TextEditingController();
  final _makingA = TextEditingController(text: '10');
  final _wastageA = TextEditingController(text: '0');
  final _stonesA = TextEditingController(text: '0');

  final _nameB = TextEditingController();
  final _rateB = TextEditingController();
  final _makingB = TextEditingController(text: '12');
  final _wastageB = TextEditingController(text: '2');
  final _stonesB = TextEditingController(text: '0');

  CompareResult? _result;
  bool _fetchingRate = false;
  GoldRateSnapshot? _rateSnapshot;
  bool _rateFetchFailed = false;

  @override
  void initState() {
    super.initState();
    _loadRate(silent: true);
  }

  @override
  void dispose() {
    for (final c in [
      _tola,
      _masha,
      _ratti,
      _nameA,
      _rateA,
      _makingA,
      _wastageA,
      _stonesA,
      _nameB,
      _rateB,
      _makingB,
      _wastageB,
      _stonesB,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _n(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Future<void> _loadRate({bool silent = false}) async {
    setState(() {
      _fetchingRate = true;
      if (!silent) _rateFetchFailed = false;
    });
    final rate = await PocketBaseService.instance.fetchOrCachedRate24k();
    if (!mounted) return;
    setState(() {
      _fetchingRate = false;
      if (rate != null) {
        _rateSnapshot = rate;
        _rateFetchFailed = false;
        final formatted = rate.rate24k.round().toString();
        if (!silent || _rateA.text.trim().isEmpty) _rateA.text = formatted;
        if (!silent || _rateB.text.trim().isEmpty) _rateB.text = formatted;
      } else if (!silent) {
        _rateFetchFailed = true;
      }
    });
  }

  void _compare() {
    final grams = Units.toGrams(
      tola: _n(_tola),
      masha: _n(_masha),
      ratti: _n(_ratti),
    );
    final quoteA = BillInput(
      weightGrams: grams,
      karat: _karat,
      ratePerTola24k: _n(_rateA),
      makingPercent: _n(_makingA),
      wastagePercent: _n(_wastageA),
      stonesCost: _n(_stonesA),
    );
    final quoteB = BillInput(
      weightGrams: grams,
      karat: _karat,
      ratePerTola24k: _n(_rateB),
      makingPercent: _n(_makingB),
      wastagePercent: _n(_wastageB),
      stonesCost: _n(_stonesB),
    );
    setState(() => _result = BillCalculator.compare(quoteA, quoteB));
  }

  Widget _numField(String label, TextEditingController c) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      );

  Widget _shopCard({
    required AppStrings s,
    required String heading,
    required String hintName,
    required TextEditingController name,
    required TextEditingController rate,
    required TextEditingController making,
    required TextEditingController wastage,
    required TextEditingController stones,
  }) =>
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(heading, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: s.shopName,
                  hintText: hintName,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              _numField(s.ratePerTolaShort, rate),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _numField(s.makingShort, making)),
                const SizedBox(width: 8),
                Expanded(child: _numField(s.wastageShort, wastage)),
              ]),
              const SizedBox(height: 10),
              _numField(s.stonesCostLabel, stones),
            ],
          ),
        ),
      );

  Widget _row(AppStrings s, String label, double a, double b,
      {bool bold = false}) {
    final style = bold
        ? Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.bold)
        : null;
    final diff = a - b;
    final diffText = diff.round() == 0
        ? s.rs(0)
        : '${diff > 0 ? '+' : '-'}${s.rs(diff.abs())}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: style)),
        Expanded(
            flex: 2,
            child: Text(s.rs(a), textAlign: TextAlign.end, style: style)),
        Expanded(
            flex: 2,
            child: Text(s.rs(b), textAlign: TextAlign.end, style: style)),
        Expanded(
            flex: 2,
            child: Text(diffText, textAlign: TextAlign.end, style: style)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final r = _result;
    final labelA =
        _nameA.text.trim().isEmpty ? s.defaultShopA : _nameA.text.trim();
    final labelB =
        _nameB.text.trim().isEmpty ? s.defaultShopB : _nameB.text.trim();

    String? rateStatus;
    if (_rateSnapshot != null) {
      rateStatus = _rateSnapshot!.fromCache
          ? s.savedRateLoaded(_rateSnapshot!.rate24k)
          : s.liveRateLoaded(_rateSnapshot!.rate24k);
    } else if (_rateFetchFailed) {
      rateStatus = s.rateFetchFailed;
    }

    String winnerText = '';
    if (r != null) {
      if (r.difference.round() == 0) {
        winnerText = s.sameTotal;
      } else if (r.difference < 0) {
        winnerText = s.cheaperBy(labelA, r.savings);
      } else {
        winnerText = s.cheaperBy(labelB, r.savings);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.compareShopsTitle),
        actions: [
          IconButton(
            tooltip: s.fetchRateTooltip,
            onPressed: _fetchingRate ? null : () => _loadRate(silent: false),
            icon: _fetchingRate
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.pieceDetails,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _numField(s.tola, _tola)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField(s.masha, _masha)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField(s.ratti, _ratti)),
                  ]),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<Karat>(
                    initialValue: _karat,
                    decoration: InputDecoration(
                      labelText: s.karat,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final k in Karat.values)
                        DropdownMenuItem(value: k, child: Text(k.label))
                    ],
                    onChanged: (k) => setState(() => _karat = k ?? Karat.k22),
                  ),
                  if (rateStatus != null) ...[
                    const SizedBox(height: 8),
                    Text(rateStatus,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
          _shopCard(
            s: s,
            heading: s.firstQuote,
            hintName: s.defaultShopA,
            name: _nameA,
            rate: _rateA,
            making: _makingA,
            wastage: _wastageA,
            stones: _stonesA,
          ),
          _shopCard(
            s: s,
            heading: s.secondQuote,
            hintName: s.defaultShopB,
            name: _nameB,
            rate: _rateB,
            making: _makingB,
            wastage: _wastageB,
            stones: _stonesB,
          ),
          FilledButton.icon(
            onPressed: _compare,
            icon: const Icon(Icons.compare_arrows),
            label: Text(s.compareQuotesButton),
          ),
          if (r != null) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      winnerText,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(flex: 2, child: Text(s.itemColumn)),
                      Expanded(
                        flex: 2,
                        child: Text(labelA,
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(labelB,
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(s.diffColumn, textAlign: TextAlign.end),
                      ),
                    ]),
                    const Divider(),
                    _row(s, s.gold, r.shopA.goldValue, r.shopB.goldValue),
                    _row(s, s.making, r.shopA.making, r.shopB.making),
                    _row(s, s.wastage, r.shopA.wastage, r.shopB.wastage),
                    _row(s, s.stones, r.shopA.stones, r.shopB.stones),
                    const Divider(),
                    _row(s, s.total, r.shopA.total, r.shopB.total, bold: true),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
