import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../services/billing_service.dart';

class ProScreen extends StatefulWidget {
  const ProScreen({super.key});

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  final _billing = BillingService.instance;

  @override
  void initState() {
    super.initState();
    _billing.loadProduct();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.proTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _billing.isProNotifier,
          _billing.productNotifier,
          _billing.storeAvailableNotifier,
          _billing.pendingNotifier,
          _billing.errorNotifier,
        ]),
        builder: (context, _) {
          final isPro = _billing.isPro;
          final product = _billing.product;
          final available = _billing.storeAvailable;
          final pending = _billing.pendingNotifier.value;
          final error = _billing.errorNotifier.value;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        isPro
                            ? Icons.workspace_premium
                            : Icons.remove_circle_outline,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isPro ? s.proActiveHeadline : s.proOfferHeadline,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isPro ? s.proActiveBody : s.proOfferBody,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      if (!isPro) ...[
                        FilledButton.icon(
                          onPressed: (!available || product == null || pending)
                              ? null
                              : () => _billing.buyRemoveAds(),
                          icon: pending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.shopping_bag_outlined),
                          label: Text(
                            product == null
                                ? s.buyProButton
                                : '${s.buyProButton} (${product.price})',
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: (!available || pending)
                              ? null
                              : () async {
                                  await _billing.restorePurchases();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(s.purchaseRestored),
                                      ),
                                    );
                                  }
                                },
                          child: Text(s.restorePurchasesButton),
                        ),
                        if (!available) ...[
                          const SizedBox(height: 12),
                          Text(
                            s.storeUnavailable,
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ] else if (product == null) ...[
                          const SizedBox(height: 12),
                          Text(
                            s.productNotConfigured,
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                      if (error != null && error.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
