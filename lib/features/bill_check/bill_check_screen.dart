import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/bill_numbers.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../models/scanned_bill_data.dart';
import '../../services/bill_scan_service.dart';
import '../../services/pocketbase_service.dart';
import '../compare/compare_screen.dart';
import 'bill_receipt.dart';

class BillCheckScreen extends StatefulWidget {
  const BillCheckScreen(
      {super.key,
      this.bill,
      this.initialShop,
      this.initialKarat = Karat.k22,
      this.initialSnapshot,
      this.initialRate});
  final SavedBill? bill;
  final String? initialShop;
  final Karat initialKarat;
  final double? initialRate;
  final GoldRateSnapshot? initialSnapshot;

  @override
  State<BillCheckScreen> createState() => _BillCheckScreenState();
}

class _BillCheckScreenState extends State<BillCheckScreen> {
  final _name = TextEditingController();
  final _grams = TextEditingController();
  final _tola = TextEditingController(text: '1');
  final _masha = TextEditingController(text: '0');
  final _ratti = TextEditingController(text: '0');
  final _rate = TextEditingController();
  final _making = TextEditingController(text: '10');
  final _wastage = TextEditingController(text: '0');
  final _stones = TextEditingController(text: '0');
  final _shop = TextEditingController();
  final _legacyTotal = TextEditingController();
  final _invalid = <TextEditingController>{};
  final _scroll = ScrollController();
  late Karat? _karat = widget.initialKarat;
  bool _useGrams = false;
  bool _fixedMaking = false;
  bool _saving = false;
  bool _fetching = false;
  bool _rateFailed = false;
  bool _legacy = false;
  bool _saved = false;
  bool _scanned = false;
  String? _notes;
  GoldRateSnapshot? _snapshot;
  SavedBill? _review;
  SavedBill? _original;

  @override
  void initState() {
    super.initState();
    _original = _review = widget.bill;
    final bill = widget.bill;
    _name.text = bill?.shopName ?? widget.initialShop ?? '';
    if (bill != null) {
      _saved = true;
      _useGrams = true;
      _grams.text = BillNumbers.format(bill.weightGrams);
      _karat = Karat.values.where((k) => k.value == bill.karat).firstOrNull;
      final input = bill.calculation;
      _legacy = input == null;
      if (input == null) {
        _legacyTotal.text = BillNumbers.format(bill.total);
        _making.clear();
      } else {
        _rate.text = BillNumbers.format(input.ratePerTola24k);
        _fixedMaking = input.makingAmount != null;
        _making.text =
            BillNumbers.format(input.makingAmount ?? input.makingPercent);
        _wastage.text = BillNumbers.format(input.wastagePercent);
        _stones.text = BillNumbers.format(input.stonesCost);
        if (input.shopTotal != null) {
          _shop.text = BillNumbers.format(input.shopTotal!);
        }
      }
    } else if (widget.initialSnapshot != null) {
      _snapshot = widget.initialSnapshot;
      _rate.text = _snapshot!.rate24k.round().toString();
    } else if (widget.initialRate != null) {
      _rate.text = BillNumbers.format(widget.initialRate!);
    } else {
      _fetchRate();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _grams,
      _tola,
      _masha,
      _ratti,
      _rate,
      _making,
      _wastage,
      _stones,
      _shop,
      _legacyTotal
    ]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _fetchRate() async {
    final previous = _rate.text;
    setState(() => _fetching = true);
    final snapshot = await PocketBaseService.instance.fetchOrCachedRate24k();
    if (!mounted) return;
    setState(() {
      _fetching = false;
      if (_rate.text != previous || _review != null) return;
      _rateFailed = snapshot == null;
      if (snapshot != null) {
        _snapshot = snapshot;
        _rate.text = snapshot.rate24k.round().toString();
        _invalid.remove(_rate);
      }
    });
  }

  Future<void> _scan() async {
    final s = AppStrings.of(context);
    try {
      final scan = await BillScanService.instance.pickAndScan(context);
      if (!mounted || scan == null) return;
      setState(() => _applyScan(scan));
    } catch (e) {
      if (mounted) {
        _message(e is BillScanException ? e.message : s.scanFailedError);
      }
    }
  }

  void _applyScan(ScannedBillData scan) {
    _invalid.clear();
    _scanned = true;
    _notes = scan.notes;
    _name.text = scan.shopName ?? widget.initialShop ?? '';
    _karat = scan.karat;
    final traditional =
        scan.tola != null || scan.masha != null || scan.ratti != null;
    _useGrams = !traditional;
    _grams.text = scan.grams == null ? '' : BillNumbers.format(scan.grams!);
    _tola.text = BillNumbers.format(scan.tola ?? 0);
    _masha.text = BillNumbers.format(scan.masha ?? 0);
    _ratti.text = BillNumbers.format(scan.ratti ?? 0);
    if (scan.ratePerTola24k != null) {
      _rate.text = BillNumbers.format(scan.ratePerTola24k!);
      _snapshot = null;
    }
    _fixedMaking = scan.makingPercent == null && scan.makingAmount != null;
    final making = scan.makingPercent ?? scan.makingAmount;
    _making.text = making == null ? '' : BillNumbers.format(making);
    _wastage.text = BillNumbers.format(scan.wastagePercent ?? 0);
    _stones.text = BillNumbers.format(scan.stonesCost ?? 0);
    _shop.text =
        scan.shopTotal == null ? '' : BillNumbers.format(scan.shopTotal!);
  }

  double _number(TextEditingController c, {bool required = false}) {
    if (!required && c.text.trim().isEmpty) return 0;
    final n = BillNumbers.parse(c.text);
    if (n == null || required && n <= 0) _invalid.add(c);
    return n ?? 0;
  }

  double _weight() => _useGrams
      ? _number(_grams, required: true)
      : Units.toGrams(
          tola: _number(_tola), masha: _number(_masha), ratti: _number(_ratti));

  void _switchUnits(Set<bool> selection) {
    final weight = _weight();
    setState(() {
      if (weight > 0 &&
          weight.isFinite &&
          !_invalid.any([_grams, _tola, _masha, _ratti].contains)) {
        if (selection.first) {
          _grams.text = BillNumbers.format(weight);
        } else {
          final units = ScannedBillData(grams: weight).resolvedWeight!;
          _tola.text = BillNumbers.format(units.tola);
          _masha.text = BillNumbers.format(units.masha);
          _ratti.text = BillNumbers.format(units.ratti);
        }
      } else {
        _grams.clear();
        _tola.clear();
        _masha.clear();
        _ratti.clear();
      }
      _useGrams = selection.first;
      _invalid.clear();
    });
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _check() {
    FocusScope.of(context).unfocus();
    final s = AppStrings.of(context);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _invalid.clear();
    final grams = _weight();
    if (grams <= 0 || !grams.isFinite) _invalid.add(_useGrams ? _grams : _tola);
    final original = _original;
    BillInput? input;
    double total;
    try {
      if (_legacy) {
        total = _number(_legacyTotal, required: true);
        if (total >= 1e13) _invalid.add(_legacyTotal);
      } else {
        final making = _number(_making);
        if (_making.text.trim().isEmpty) _invalid.add(_making);
        input = BillInput(
          weightGrams: grams,
          karat: _karat ?? Karat.k22,
          ratePerTola24k: _number(_rate, required: true),
          makingPercent: _fixedMaking ? 0 : making,
          makingAmount: _fixedMaking ? making : null,
          wastagePercent: _number(_wastage),
          stonesCost: _number(_stones),
          shopTotal: _shop.text.trim().isEmpty ? null : _number(_shop),
        );
        total = BillCalculator.check(input).total;
      }
      if (_invalid.isNotEmpty || _karat == null) throw ArgumentError();
    } on ArgumentError {
      setState(() {});
      _message(s.invalidBill);
      return;
    }
    setState(() {
      _saved = false;
      _review = SavedBill(
        id: original?.id ?? SavedBill.newId(),
        createdAt: original?.createdAt ?? DateTime.now(),
        remoteId: original?.remoteId,
        shopName: _name.text.trim().isEmpty ? s.shop : _name.text.trim(),
        weightGrams: grams,
        karat: _karat!.value,
        total: total,
        calculation: input,
      );
    });
  }

  Future<void> _save() async {
    if (_saving || _saved) return;
    final s = AppStrings.of(context);
    setState(() => _saving = true);
    final pb = PocketBaseService.instance;
    try {
      final saved = await pb.saveBill(_review!);
      if (!mounted) return;
      setState(() {
        _original = _review = saved;
        _saved = true;
      });
    } catch (_) {
      if (mounted) _message(s.failedSave);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController c,
          {Widget? suffix, String? helper}) =>
      TextField(
        key: ObjectKey(c),
        controller: c,
        keyboardType: c == _name
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onChanged: (_) {
          if (_invalid.contains(c) || c == _rate && _snapshot != null) {
            setState(() {
              _invalid.remove(c);
              if (c == _rate) _snapshot = null;
            });
          }
        },
        decoration: InputDecoration(
            labelText: label,
            suffixIcon: suffix,
            helperText: helper,
            helperMaxLines: 2,
            errorText: _invalid.contains(c)
                ? AppStrings.of(context).invalidValue
                : null),
      );

  Widget _group(IconData icon, String title, List<Widget> fields) => Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Icon(icon, color: Theme.of(context).colorScheme.secondary),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(title,
                          style: Theme.of(context).textTheme.titleMedium)),
                ]),
                for (final field in fields) ...[
                  const SizedBox(height: 14),
                  field
                ],
              ],
            )),
      );

  void _edit() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _review = null);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final review = _review;
    final showEdit = review != null && !_saved;
    final title = review != null
        ? s.breakdown
        : _original != null
            ? s.editBill
            : s.checkBillTitle;
    return PopScope(
      canPop: !_saving && !showEdit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && showEdit) _edit();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          top: false,
          child: review != null
              ? BillReceipt(
                  bill: review,
                  saved: _saved,
                  saving: _saving,
                  signedIn: PocketBaseService.instance.signedIn,
                  onEdit: _edit,
                  onSave: _save,
                  editing: _original != null,
                  onCompare: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CompareScreen(firstBill: review))),
                )
              : SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_original == null)
                          Card(
                              color: scheme.secondaryContainer,
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18)),
                                onTap: _scan,
                                leading: Icon(Icons.document_scanner_outlined,
                                    color: scheme.secondary),
                                title: Text(s.scanBillTitle),
                                subtitle: Text(s.scanBillSub),
                                trailing: const Icon(Icons.arrow_forward_ios,
                                    size: 14),
                              )),
                        if (_scanned)
                          Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text([
                                s.reviewScan,
                                if (_notes != null) _notes!
                              ].join('\n'))),
                        _group(Icons.diamond_outlined, s.pieceDetails, [
                          _field(s.shopNameOptional, _name),
                          SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                    value: false,
                                    label: Text('${s.tola} / ${s.masha}')),
                                ButtonSegment(value: true, label: Text(s.grams))
                              ],
                              selected: {_useGrams},
                              onSelectionChanged: _switchUnits),
                          if (_useGrams)
                            _field(s.grams, _grams)
                          else
                            Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _field(s.tola, _tola)),
                                  const SizedBox(width: 8),
                                  Expanded(child: _field(s.masha, _masha)),
                                  const SizedBox(width: 8),
                                  Expanded(child: _field(s.ratti, _ratti)),
                                ]),
                          SegmentedButton<Karat>(
                            showSelectedIcon: false,
                            emptySelectionAllowed: _karat == null,
                            segments: [
                              for (final k in Karat.values)
                                ButtonSegment(value: k, label: Text(k.label))
                            ],
                            selected: {if (_karat != null) _karat!},
                            onSelectionChanged: (values) =>
                                setState(() => _karat = values.firstOrNull),
                          ),
                          if (_karat == null)
                            Text(s.karat,
                                style: TextStyle(color: scheme.error)),
                          if (!_legacy)
                            _field(s.ratePerTolaLabel, _rate,
                                helper: _snapshot == null
                                    ? (_rateFailed ? s.rateFetchFailed : null)
                                    : _snapshot!.fromCache
                                        ? s.savedRateLoaded(_snapshot!.rate24k)
                                        : _snapshot!.source == 'live_market'
                                            ? s.rateSpotTag
                                            : s.liveRateLoaded(
                                                _snapshot!.rate24k),
                                suffix: IconButton(
                                    tooltip: s.fetchRateTooltip,
                                    onPressed: _fetching ? null : _fetchRate,
                                    icon: _fetching
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2))
                                        : const Icon(
                                            Icons.cloud_download_outlined))),
                          Text(s.useNetWeight,
                              style: theme.textTheme.bodySmall),
                        ]),
                        if (_legacy)
                          _group(Icons.history, s.total, [
                            Text(s.legacyBill),
                            _field(s.total, _legacyTotal),
                            OutlinedButton(
                                onPressed: () =>
                                    setState(() => _legacy = false),
                                child: Text(s.recalculate)),
                          ])
                        else
                          _group(Icons.calculate_outlined, s.charges, [
                            SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                    value: false, label: Text(s.makingShort)),
                                ButtonSegment(
                                    value: true, label: Text(s.flatMaking)),
                              ],
                              selected: {_fixedMaking},
                              onSelectionChanged: (values) => setState(() {
                                _fixedMaking = values.first;
                                _making.clear();
                              }),
                            ),
                            _field(
                                _fixedMaking
                                    ? s.flatMaking
                                    : s.makingPercentLabel,
                                _making),
                            _field(s.wastagePercentLabel, _wastage),
                            _field(s.stonesCostLabel, _stones),
                            _field(s.shopTotalLabel, _shop),
                          ]),
                        FilledButton.icon(
                            onPressed: _check,
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: Text(
                                _legacy ? s.breakdown : s.checkBillButton)),
                      ]),
                ),
        ),
      ),
    );
  }
}
