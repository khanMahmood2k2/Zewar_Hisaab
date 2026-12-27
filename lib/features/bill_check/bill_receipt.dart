import 'package:material_ui/material_ui.dart';
import '../../core/bill_calculator.dart';
import '../../core/bill_numbers.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../theme/app_colors.dart';

class BillReceipt extends StatelessWidget {
  const BillReceipt(
      {super.key,
      required this.bill,
      required this.saved,
      required this.signedIn,
      required this.saving,
      required this.editing,
      required this.onEdit,
      required this.onSave,
      required this.onCompare});
  final SavedBill bill;
  final bool saved, saving, editing, signedIn;
  final VoidCallback onEdit, onSave, onCompare;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final input = bill.calculation;
    final result = input == null ? null : BillCalculator.check(input);
    final gap = result?.gapToShop;
    Widget line(String name, double value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(child: Text(name)),
          const SizedBox(width: 8),
          Flexible(
              child: Text(s.money(value),
                  textAlign: TextAlign.end, style: theme.textTheme.titleSmall)),
        ]));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DecoratedBox(
            decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(24)),
            child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.diamond_outlined,
                            color: AppColors.goldLight),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(bill.shopName,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(color: Colors.white))),
                        if (saved)
                          const Icon(Icons.check_circle_outline,
                              color: AppColors.goldLight),
                      ]),
                      const SizedBox(height: 22),
                      Text(s.total,
                          style: const TextStyle(color: AppColors.goldLight)),
                      Text(s.money(bill.total),
                          style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                      const SizedBox(height: 8),
                      Text(
                          '${bill.karat}K   •   ${BillNumbers.format(bill.weightGrams)} g   •   ${MaterialLocalizations.of(context).formatShortDate(bill.createdAt.toLocal())}',
                          style: const TextStyle(color: Colors.white)),
                    ]))),
        const SizedBox(height: 12),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (input != null && result != null) ...[
                        line(s.goldPerTola, input.ratePerTola24k),
                        const Divider(),
                        line(s.gold, result.goldValue),
                        line(
                            input.makingAmount != null
                                ? s.making
                                : '${s.making} · ${BillNumbers.format(input.makingPercent)}%',
                            result.making),
                        line(
                            '${s.wastage} · ${BillNumbers.format(input.wastagePercent)}%',
                            result.wastage),
                        line(s.stones, result.stones),
                        if (gap != null) ...[
                          const Divider(),
                          line(s.printedTotal, input.shopTotal!),
                          Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: gap > 0
                                      ? colors.secondaryContainer
                                      : colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(14)),
                              child: Text(s.billDifference(gap),
                                  style: theme.textTheme.titleSmall)),
                        ],
                      ] else
                        Text(s.legacyBill),
                    ]))),
        if (saved)
          Semantics(
              liveRegion: true,
              child: Row(children: [
                Icon(
                    bill.isBackedUp
                        ? Icons.cloud_done_outlined
                        : Icons.phone_android_outlined,
                    color: colors.primary,
                    size: 20),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        bill.isBackedUp
                            ? s.savedAndBackedUp
                            : signedIn
                                ? s.pendingUpload
                                : s.savedLocally,
                        style: theme.textTheme.bodySmall)),
              ]))
        else
          FilledButton.icon(
              onPressed: saving ? null : onSave,
              icon: const Icon(Icons.check),
              label: Text(editing ? s.saveChanges : s.saveRecordButton)),
        if (saving) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: saving ? null : onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: Text(s.editBill)),
        if (input != null)
          TextButton.icon(
              onPressed: saving ? null : onCompare,
              icon: const Icon(Icons.compare_arrows),
              label: Text(s.compareShopsTitle)),
      ]),
    );
  }
}
