import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/bill_numbers.dart';
import '../../models/bill.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../models/scanned_bill_data.dart';
import '../../services/bill_scan_service.dart';
import '../../services/pocketbase_service.dart';

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, this.firstBill});
  final SavedBill? firstBill;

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

  final _resultKey = GlobalKey();
  CompareResult? _result;
  bool _flatA = false;
  bool _flatB = false;

  void _invalidate() {
    if (_result != null) setState(() => _result = null);
  }

  bool _fetchingRate = false;
  GoldRateSnapshot? _rateSnapshot;
  bool _rateFetchFailed = false;
  String? _scanNoteA;
  String? _scanNoteB;

  @override
  void initState() {
    super.initState();
    for (final c in [
      _tola,
      _masha,
      _ratti,
      _rateA,
      _rateB,
      _makingA,
      _makingB,
      _wastageA,
      _wastageB,
      _stonesA,
      _stonesB
    ]) {
      c.addListener(_invalidate);
    }
    final bill = widget.firstBill;
    final input = bill?.calculation;
    if (input == null) {
      _loadRate(silent: true);
    } else {
      _nameA.text = bill!.shopName;
      final w = ScannedBillData(grams: input.weightGrams).resolvedWeight!;
      _tola.text = _fmtNum(w.tola);
      _masha.text = _fmtNum(w.masha);
      _ratti.text = _fmtNum(w.ratti);
      _karat = input.karat;
      _rateA.text = _rateB.text = _fmtNum(input.ratePerTola24k);
      _makingA.text = _fmtNum(input.makingAmount ?? input.makingPercent);
      _flatA = input.makingAmount != null;
      _wastageA.text = _fmtNum(input.wastagePercent);
      _stonesA.text = _fmtNum(input.stonesCost);
    }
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

  double _n(TextEditingController c) {
    if (c.text.trim().isEmpty) return 0;
    return BillNumbers.parse(c.text) ?? double.nan;
  }

  String _fmtNum(double v) => BillNumbers.format(v);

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

  Future<void> _scanQuote({required bool isFirst}) async {
    final s = AppStrings.of(context);
    try {
      final scanned = await BillScanService.instance.pickAndScan(context);
      if (scanned == null || !mounted) return;
      _applyScannedQuote(scanned, isFirst: isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.scanQuoteSuccessMsg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(e is BillScanException ? e.message : s.scanFailedError)),
      );
    }
  }

  void _applyScannedQuote(ScannedBillData d, {required bool isFirst}) {
    final nameCtrl = isFirst ? _nameA : _nameB;
    final rateCtrl = isFirst ? _rateA : _rateB;
    final makingCtrl = isFirst ? _makingA : _makingB;
    final wastageCtrl = isFirst ? _wastageA : _wastageB;
    final stonesCtrl = isFirst ? _stonesA : _stonesB;

    // Only the first quote sets the common piece.
    final weight = d.resolvedWeight;
    if (weight != null && isFirst) {
      _tola.text = _fmtNum(weight.tola);
      _masha.text = _fmtNum(weight.masha);
      _ratti.text = _fmtNum(weight.ratti);
    }
    if (d.karat != null && isFirst) _karat = d.karat!;

    if (d.shopName != null) nameCtrl.text = d.shopName!;
    if (d.ratePerTola24k != null) {
      rateCtrl.text = _fmtNum(d.ratePerTola24k!);
    }
    final flat = d.makingPercent == null && d.makingAmount != null;
    final making = d.makingPercent ?? d.makingAmount;
    makingCtrl.text = making == null ? '' : _fmtNum(making);
    wastageCtrl.text = _fmtNum(d.wastagePercent ?? 0);
    stonesCtrl.text = _fmtNum(d.stonesCost ?? 0);
    final note = [
      AppStrings.of(context).reviewScan,
      if (d.notes != null) d.notes!
    ].join(' ');
    setState(() {
      _result = null;
      if (isFirst) {
        _flatA = flat;
        _scanNoteA = note;
      } else {
        _flatB = flat;
        _scanNoteB = note;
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
      makingPercent: _flatA ? 0 : _n(_makingA),
      makingAmount: _flatA ? _n(_makingA) : null,
      wastagePercent: _n(_wastageA),
      stonesCost: _n(_stonesA),
    );
    final quoteB = BillInput(
      weightGrams: grams,
      karat: _karat,
      ratePerTola24k: _n(_rateB),
      makingPercent: _flatB ? 0 : _n(_makingB),
      makingAmount: _flatB ? _n(_makingB) : null,
      wastagePercent: _n(_wastageB),
      stonesCost: _n(_stonesB),
    );
    try {
      if (_makingA.text.trim().isEmpty || _makingB.text.trim().isEmpty) {
        throw ArgumentError();
      }
      final result = BillCalculator.compare(quoteA, quoteB);
      FocusScope.of(context).unfocus();
      setState(() => _result = result);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _resultKey.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(target,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic);
        }
      });
    } on ArgumentError {
      setState(() => _result = null);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).invalidBill)));
    }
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
    required VoidCallback onScan,
    String? scanNote,
  }) =>
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      heading,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onScan,
                    icon: const Icon(Icons.document_scanner_outlined, size: 18),
                    label: Text(
                      s.scanQuoteButton,
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              if (scanNote != null) ...[
                const SizedBox(height: 4),
                Text(
                  scanNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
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
                Expanded(
                    child: _numField(
                        (making == _makingA ? _flatA : _flatB)
                            ? s.flatMaking
                            : s.makingShort,
                        making)),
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
    final diff = BillCalculator.difference(a, b);
    final diffText =
        diff == 0 ? s.rs(0) : '${diff > 0 ? '+' : '-'}${s.money(diff.abs())}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: style)),
        Expanded(
            flex: 2,
            child: Text(s.money(a), textAlign: TextAlign.end, style: style)),
        Expanded(
            flex: 2,
            child: Text(s.money(b), textAlign: TextAlign.end, style: style)),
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
          : _rateSnapshot!.source == 'live_market'
              ? s.rateSpotTag
              : s.liveRateLoaded(_rateSnapshot!.rate24k);
    } else if (_rateFetchFailed) {
      rateStatus = s.rateFetchFailed;
    }

    String winnerText = '';
    if (r != null) {
      if (r.difference == 0) {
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                    key: ValueKey(_karat),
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
                    onChanged: (k) => setState(() {
                      _karat = k ?? Karat.k22;
                      _result = null;
                    }),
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
            onScan: () => _scanQuote(isFirst: true),
            scanNote: _scanNoteA,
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
            onScan: () => _scanQuote(isFirst: false),
            scanNote: _scanNoteB,
          ),
          FilledButton.icon(
            onPressed: _compare,
            icon: const Icon(Icons.compare_arrows),
            label: Text(s.compareQuotesButton),
          ),
          if (r != null) ...[
            const SizedBox(height: 16),
            Card(
              key: _resultKey,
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
        ]),
      ),
    );
  }
}
