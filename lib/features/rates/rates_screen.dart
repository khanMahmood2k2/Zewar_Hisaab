import 'package:material_ui/material_ui.dart';
import '../../core/gold_rates.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../services/pocketbase_service.dart';
import '../bill_check/bill_check_screen.dart';

class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key, this.initialRates});

  final PakistanRates? initialRates;

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  PakistanRates? _rates;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _rates = widget.initialRates;
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final fresh = await PocketBaseService.instance.fetchPakistanRates();
    if (mounted) {
      setState(() {
        if (fresh != null) _rates = fresh;
        _loading = false;
      });
    }
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year;
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  String _sourceLabel(AppStrings s, PakistanRates r) {
    if (r.fromCache) return s.rateCachedTag;
    if (r.source == 'pocketbase') return s.ratePbTag;
    return r.source == 'live_market' ? s.rateSpotTag : s.rateLiveTag;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final r = _rates;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.pakistanRatesTitle),
        actions: [
          IconButton(
            tooltip: s.refresh,
            onPressed: _loading ? null : _refresh,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (r == null && _loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (r == null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 40),
                      const SizedBox(height: 8),
                      Text(s.rateUnavailable, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: Text(s.refresh),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              s.goldRatesHeading,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Chip(
                            label: Text(
                              _sourceLabel(s, r),
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            s.purityCol,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            s.perTolaCol,
                            textAlign: TextAlign.end,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            s.per10gCol,
                            textAlign: TextAlign.end,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            s.perGramCol,
                            textAlign: TextAlign.end,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ]),
                      const Divider(),
                      for (final k in Karat.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                k.label,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                s.rs(r.perTola(k)),
                                textAlign: TextAlign.end,
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                s.rs(r.per10Grams(k)),
                                textAlign: TextAlign.end,
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                s.rs(r.perGram(k)),
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ]),
                        ),
                    ],
                  ),
                ),
              ),
              if (r.silverPerTola != null) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.silverRatesHeading,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: _MetricTile(
                              label: s.perTolaCol,
                              value: s.rs(r.silverPerTola!),
                            ),
                          ),
                          Expanded(
                            child: _MetricTile(
                              label: s.per10gCol,
                              value: s.rs(r.silverPer10Grams!),
                            ),
                          ),
                          Expanded(
                            child: _MetricTile(
                              label: s.perGramCol,
                              value: s.rs(r.silverPerGram!),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.marketDetailsHeading,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      if (r.xauUsdPerOz != null)
                        Text(
                          '${s.intlGoldLabel}: \$${r.xauUsdPerOz!.toStringAsFixed(2)}',
                        ),
                      if (r.usdToPkr != null)
                        Text(
                          '${s.usdPkrLabel}: ${r.usdToPkr!.toStringAsFixed(2)}',
                        ),
                      if (r.updatedAt != null)
                        Text(
                          '${s.updatedAtLabel}: ${_formatDateTime(r.updatedAt!)}',
                        ),
                      Text(
                        '${s.nextUpdateScheduleLabel}: ${s.nextUpdateScheduleValue}',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.localBazaarNote,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => BillCheckScreen(initialSnapshot: r)),
                ),
                icon: const Icon(Icons.receipt_long),
                label: Text(s.useInBillCheck),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      );
}
