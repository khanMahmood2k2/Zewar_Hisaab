import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages Google Play Billing (one-time "Remove Ads / Pro" non-consumable).
class BillingService {
  BillingService._();
  static final instance = BillingService._();

  static const String removeAdsProductId = String.fromEnvironment(
    'PRO_PRODUCT_ID',
    defaultValue: 'zewar_remove_ads',
  );
  static const String _proPrefKey = 'is_pro_user';

  final ValueNotifier<bool> isProNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<ProductDetails?> productNotifier =
      ValueNotifier<ProductDetails?>(null);
  final ValueNotifier<bool> storeAvailableNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> pendingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> errorNotifier = ValueNotifier<String?>(null);

  bool get isPro => isProNotifier.value;
  ProductDetails? get product => productNotifier.value;
  bool get storeAvailable => storeAvailableNotifier.value;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  bool _initialized = false;

  bool get _platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    isProNotifier.value = prefs.getBool(_proPrefKey) ?? false;

    if (!_platformSupported) return;

    try {
      final iap = InAppPurchase.instance;
      final available = await iap.isAvailable();
      storeAvailableNotifier.value = available;
      if (!available) return;

      _purchaseSub = iap.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object err) {
          pendingNotifier.value = false;
          errorNotifier.value = err.toString();
        },
      );

      await loadProduct();
    } catch (_) {
      storeAvailableNotifier.value = false;
    }
  }

  Future<void> loadProduct() async {
    if (!storeAvailableNotifier.value) return;
    try {
      final response = await InAppPurchase.instance
          .queryProductDetails({removeAdsProductId});
      if (response.productDetails.isNotEmpty) {
        productNotifier.value = response.productDetails.first;
      } else {
        productNotifier.value = null;
      }
      errorNotifier.value = response.error?.message;
    } catch (e) {
      errorNotifier.value = e.toString();
    }
  }

  Future<bool> buyRemoveAds() async {
    final details = productNotifier.value;
    if (!storeAvailableNotifier.value || details == null) return false;
    errorNotifier.value = null;
    final param = PurchaseParam(productDetails: details);
    return InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restorePurchases() async {
    if (!storeAvailableNotifier.value) return;
    errorNotifier.value = null;
    await InAppPurchase.instance.restorePurchases();
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> updates) async {
    for (final purchase in updates) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          pendingNotifier.value = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          pendingNotifier.value = false;
          if (purchase.productID == removeAdsProductId) {
            await _setPro(true);
          }
        case PurchaseStatus.error:
          pendingNotifier.value = false;
          errorNotifier.value = purchase.error?.message ?? 'Purchase failed';
        case PurchaseStatus.canceled:
          pendingNotifier.value = false;
      }

      if (purchase.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(purchase);
      }
    }
  }

  Future<void> _setPro(bool value) async {
    isProNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_proPrefKey, value);
  }

  void dispose() {
    _purchaseSub?.cancel();
  }
}
