import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';

import 'billing_gateway.dart';
import 'subscription_config.dart';
import 'subscription_plan.dart';

class SubscriptionService with WidgetsBindingObserver {
  SubscriptionService(
    this._billing, {
    this.config = const SubscriptionConfig(),
  }) {
    plans.assignAll(_fallbackPlans());
  }

  final BillingGateway _billing;
  final SubscriptionConfig config;

  final isPro = false.obs;
  final entitlementKnown = false.obs;
  final storeAvailable = false.obs;
  final loading = false.obs;
  final purchasePending = false.obs;
  final error = ''.obs;
  final notice = ''.obs;
  final plans = <SubscriptionPlan>[].obs;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  Future<void>? _initializeFuture;
  bool _observerAdded = false;

  SubscriptionPlan get weeklyPlan =>
      planFor(SubscriptionPeriod.weekly) ?? _fallbackPlans().first;

  SubscriptionPlan get yearlyPlan =>
      planFor(SubscriptionPeriod.yearly) ?? _fallbackPlans().last;

  SubscriptionPlan? planFor(SubscriptionPeriod period) {
    for (final plan in plans) {
      if (plan.period == period) return plan;
    }
    return null;
  }

  int? get yearlySavingsPercent {
    final week = weeklyPlan;
    final year = yearlyPlan;
    if (week.rawPrice <= 0 ||
        year.rawPrice <= 0 ||
        week.currencyCode != year.currencyCode) {
      return null;
    }
    final fullYear = week.rawPrice * 52;
    if (fullYear <= year.rawPrice) return null;
    return (((fullYear - year.rawPrice) / fullYear) * 100).round();
  }

  String get yearlyWeeklyEquivalent {
    final plan = yearlyPlan;
    final weekly = plan.rawPrice / 52;
    final symbol = plan.fromStore && plan.productDetails != null
        ? plan.productDetails!.currencySymbol
        : r'US$';
    return '$symbol${weekly.toStringAsFixed(2)}';
  }

  void startListening() {
    if (_purchaseSubscription != null) return;
    _purchaseSubscription = _billing.purchaseStream.listen(
      _handlePurchaseUpdates,
      onError: (Object value) {
        error.value = 'purchase_update_failed';
        purchasePending.value = false;
        entitlementKnown.value = true;
      },
    );
    if (!_observerAdded) {
      WidgetsBinding.instance.addObserver(this);
      _observerAdded = true;
    }
  }

  Future<void> initialize() => _initializeFuture ??= _initialize();

  Future<void> _initialize() async {
    startListening();
    loading.value = true;
    error.value = '';
    notice.value = '';
    if (!config.isStoreConfigured) {
      entitlementKnown.value = true;
      error.value = 'purchase_not_configured';
      loading.value = false;
      return;
    }

    try {
      storeAvailable.value = await _billing.isAvailable();
      if (!storeAvailable.value) {
        entitlementKnown.value = true;
        error.value = 'purchase_store_unavailable';
        return;
      }
      final response = await _billing.queryProductDetails(config.productIds);
      plans.assignAll(_plansFromProducts(response.productDetails));
      if (response.error != null) {
        error.value = 'purchase_products_unavailable';
      } else if (response.notFoundIDs.isNotEmpty ||
          plans.any((plan) => !plan.isPurchasable)) {
        error.value = 'purchase_products_unavailable';
      }
      await _billing.restorePurchases();
      await Future<void>.delayed(Duration.zero);
      entitlementKnown.value = true;
    } catch (_) {
      entitlementKnown.value = true;
      error.value = 'purchase_store_unavailable';
    } finally {
      loading.value = false;
    }
  }

  Future<bool> purchase(SubscriptionPeriod period) async {
    if (purchasePending.value) return false;
    final plan = planFor(period);
    final details = plan?.productDetails;
    if (details == null || !config.isStoreConfigured) {
      error.value = 'purchase_not_configured';
      return false;
    }
    error.value = '';
    notice.value = '';
    purchasePending.value = true;
    try {
      final launched = await _billing.buySubscription(details);
      if (!launched) {
        purchasePending.value = false;
        error.value = 'purchase_launch_failed';
      }
      return launched;
    } catch (_) {
      purchasePending.value = false;
      error.value = 'purchase_launch_failed';
      return false;
    }
  }

  Future<void> restore({bool userInitiated = true}) async {
    if (!config.isStoreConfigured) {
      error.value = 'purchase_not_configured';
      return;
    }
    loading.value = true;
    error.value = '';
    notice.value = '';
    try {
      await _billing.restorePurchases();
      await Future<void>.delayed(Duration.zero);
      if (userInitiated) {
        notice.value = isPro.value
            ? 'purchase_restore_success'
            : 'purchase_restore_empty';
      }
    } catch (_) {
      error.value = 'purchase_restore_failed';
    } finally {
      entitlementKnown.value = true;
      loading.value = false;
    }
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    final configuredIds = config.productIds;
    final matching = purchases
        .where((purchase) => configuredIds.contains(purchase.productID))
        .toList(growable: false);
    final isRestoreSnapshot =
        purchases.isEmpty ||
        purchases.every(
          (purchase) => purchase.status == PurchaseStatus.restored,
        );

    if (isRestoreSnapshot) {
      isPro.value = matching.any(
        (purchase) => purchase.status == PurchaseStatus.restored,
      );
      entitlementKnown.value = true;
      purchasePending.value = false;
    }

    for (final purchase in matching) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          purchasePending.value = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          isPro.value = true;
          entitlementKnown.value = true;
          purchasePending.value = false;
          error.value = '';
          if (purchase.pendingCompletePurchase) {
            try {
              await _billing.completePurchase(purchase);
            } catch (_) {
              error.value = 'purchase_complete_failed';
            }
          }
        case PurchaseStatus.canceled:
          purchasePending.value = false;
          notice.value = 'purchase_canceled';
        case PurchaseStatus.error:
          purchasePending.value = false;
          error.value = 'purchase_failed';
      }
    }
  }

  List<SubscriptionPlan> _fallbackPlans() => <SubscriptionPlan>[
    SubscriptionPlan(
      period: SubscriptionPeriod.weekly,
      productId: config.weeklyProductId.trim(),
      displayPrice: r'US$5',
      rawPrice: config.weeklyFallbackPrice,
      currencyCode: 'USD',
      trialDays: config.isStoreConfigured ? 0 : 3,
    ),
    SubscriptionPlan(
      period: SubscriptionPeriod.yearly,
      productId: config.yearlyProductId.trim(),
      displayPrice: r'US$20',
      rawPrice: config.yearlyFallbackPrice,
      currencyCode: 'USD',
      trialDays: config.isStoreConfigured ? 0 : 3,
    ),
  ];

  List<SubscriptionPlan> _plansFromProducts(List<ProductDetails> products) =>
      <SubscriptionPlan>[
        _planFromProducts(
          period: SubscriptionPeriod.weekly,
          productId: config.weeklyProductId.trim(),
          products: products,
          fallbackPrice: config.weeklyFallbackPrice,
        ),
        _planFromProducts(
          period: SubscriptionPeriod.yearly,
          productId: config.yearlyProductId.trim(),
          products: products,
          fallbackPrice: config.yearlyFallbackPrice,
        ),
      ];

  SubscriptionPlan _planFromProducts({
    required SubscriptionPeriod period,
    required String productId,
    required List<ProductDetails> products,
    required double fallbackPrice,
  }) {
    final candidates = products
        .where((product) => product.id == productId)
        .toList(growable: false);
    ProductDetails? selected;
    for (final candidate in candidates) {
      if (_hasThreeDayTrial(candidate)) {
        selected = candidate;
        break;
      }
    }
    selected ??=
        _basePlanCandidate(candidates) ??
        (candidates.isEmpty ? null : candidates.first);
    if (selected == null) {
      return SubscriptionPlan(
        period: period,
        productId: productId,
        displayPrice: period == SubscriptionPeriod.weekly ? r'US$5' : r'US$20',
        rawPrice: fallbackPrice,
        currencyCode: 'USD',
      );
    }

    var displayPrice = selected.price;
    var rawPrice = selected.rawPrice;
    var currencyCode = selected.currencyCode;
    if (selected is GooglePlayProductDetails) {
      final offer = _offerFor(selected);
      if (offer != null) {
        final paidPhases = offer.pricingPhases
            .where((phase) => phase.priceAmountMicros > 0)
            .toList(growable: false);
        if (paidPhases.isNotEmpty) {
          final recurring = paidPhases.last;
          displayPrice = recurring.formattedPrice;
          rawPrice = recurring.priceAmountMicros / 1000000;
          currencyCode = recurring.priceCurrencyCode;
        }
      }
    }

    return SubscriptionPlan(
      period: period,
      productId: productId,
      displayPrice: displayPrice,
      rawPrice: rawPrice,
      currencyCode: currencyCode,
      productDetails: selected,
      trialDays: _hasThreeDayTrial(selected) ? 3 : 0,
      fromStore: true,
    );
  }

  ProductDetails? _basePlanCandidate(List<ProductDetails> products) {
    for (final product in products) {
      if (product is GooglePlayProductDetails) {
        final offer = _offerFor(product);
        if (offer?.offerId == null) return product;
      }
    }
    return null;
  }

  SubscriptionOfferDetailsWrapper? _offerFor(GooglePlayProductDetails product) {
    final index = product.subscriptionIndex;
    final offers = product.productDetails.subscriptionOfferDetails;
    if (index == null || offers == null || index >= offers.length) return null;
    return offers[index];
  }

  bool _hasThreeDayTrial(ProductDetails product) {
    if (product is! GooglePlayProductDetails) return false;
    final offer = _offerFor(product);
    return offer?.pricingPhases.any(
          (phase) =>
              phase.priceAmountMicros == 0 && phase.billingPeriod == 'P3D',
        ) ??
        false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        entitlementKnown.value &&
        config.isStoreConfigured &&
        !loading.value) {
      unawaited(restore(userInitiated: false));
    }
  }

  void dispose() {
    if (_observerAdded) {
      WidgetsBinding.instance.removeObserver(this);
      _observerAdded = false;
    }
    _purchaseSubscription?.cancel();
    _purchaseSubscription = null;
  }
}
