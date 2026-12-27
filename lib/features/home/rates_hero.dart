import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/gold_rates.dart';
import '../../core/units.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_colors.dart';

class RatesHero extends StatelessWidget {
  const RatesHero(
      {super.key,
      required this.rate,
      required this.loading,
      required this.onRefresh,
      required this.selected,
      required this.onSelect,
      required this.onOpen});
  final PakistanRates? rate;
  final bool loading;
  final VoidCallback onRefresh, onOpen;

  final Karat selected;
  final ValueChanged<Karat> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final current = rate;
    final tag = current == null
        ? ''
        : current.fromCache
            ? s.rateCachedTag
            : current.source == 'pocketbase'
                ? s.ratePbTag
                : current.source == 'live_market'
                    ? s.rateSpotTag
                    : s.rateLiveTag;
    final text = current == null
        ? (loading ? '—' : s.rateUnavailable)
        : s.money(current.perTola(selected).roundToDouble());
    return Material(
      elevation: 5,
      shadowColor: AppColors.maroon.withValues(alpha: .35),
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.brandGradient),
          child: InkWell(
              onTap: onOpen,
              child: Stack(children: [
                const PositionedDirectional(
                    top: -42,
                    end: -52,
                    child: IgnorePointer(
                        child: CustomPaint(
                            size: Size.square(230), painter: _Rosette()))),
                Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(s.pakistanRatesTitle,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                        color: AppColors.goldLight))),
                            IconButton(
                                tooltip: s.refresh,
                                onPressed: loading ? null : onRefresh,
                                icon: loading
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                            color: AppColors.goldLight,
                                            strokeWidth: 2))
                                    : const Icon(Icons.refresh_rounded,
                                        color: Colors.white, size: 21)),
                          ]),
                          AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              layoutBuilder: (current, previous) =>
                                  Stack(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      children: [
                                        ...previous,
                                        if (current != null) current
                                      ]),
                              child: Text(text,
                                  key: ValueKey(text),
                                  style: (rate == null
                                          ? theme.textTheme.titleMedium
                                          : theme.textTheme.headlineMedium)
                                      ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -.5))),
                          const SizedBox(height: 4),
                          Text(
                              [
                                '${selected.label} · ${s.perTolaCol}',
                                if (tag.isNotEmpty) tag
                              ].join('   /   '),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                          const SizedBox(height: 16),
                          Row(children: [
                            for (final k in Karat.values)
                              Expanded(
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 2),
                                      child: Semantics(
                                          button: true,
                                          selected: selected == k,
                                          child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              onTap: () => onSelect(k),
                                              child: AnimatedContainer(
                                                  duration: const Duration(
                                                      milliseconds: 180),
                                                  alignment: Alignment.center,
                                                  padding: const EdgeInsets
                                                      .symmetric(vertical: 11),
                                                  decoration: BoxDecoration(
                                                      color: selected == k
                                                          ? AppColors.goldLight
                                                          : Colors.white
                                                              .withValues(
                                                                  alpha: .1),
                                                      borderRadius:
                                                          BorderRadius.circular(12)),
                                                  child: Text(k.label, style: TextStyle(fontWeight: FontWeight.bold, color: selected == k ? AppColors.maroonDark : Colors.white))))))),
                          ]),
                          const SizedBox(height: 14),
                          Row(children: [
                            Expanded(
                                child: Text(s.viewAllRates,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13))),
                            const Icon(Icons.arrow_forward_rounded,
                                color: AppColors.goldLight, size: 18),
                          ]),
                        ])),
              ]))),
    );
  }
}

/// Faceted gold linework, clipped to the corner of the rates card.
class _Rosette extends CustomPainter {
  const _Rosette();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85
      ..color = AppColors.goldLight.withValues(alpha: .23);
    for (final radius in [20.0, 37.0, 67.0, 105.0]) {
      canvas.drawCircle(Offset.zero, radius, ink);
    }
    for (var i = 0; i < 16; i++) {
      canvas.rotate(math.pi / 8);
      canvas.drawPath(
          Path()
            ..moveTo(20, 0)
            ..lineTo(62, 13)
            ..lineTo(105, 0)
            ..lineTo(62, -13)
            ..close(),
          ink);
      canvas.drawPath(
          Path()
            ..moveTo(37, 0)
            ..lineTo(78, 16)
            ..lineTo(105, 0)
            ..lineTo(78, -16)
            ..close(),
          ink);
      canvas.drawCircle(const Offset(88, 0), 3, ink);
    }
  }

  @override
  bool shouldRepaint(_Rosette oldDelegate) => false;
}
