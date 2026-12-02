import 'package:get/get.dart';

import '../../core/ads/remote_config_service.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/di/di.dart';
import '../../core/purchases/pro_access_service.dart';
import '../../core/purchases/subscription_plan.dart';
import '../../core/purchases/subscription_service.dart';

class ProController extends GetxController {
  ProController(
    this.subscriptions,
    this.access, {
    required this.source,
    this.resumeRoute,
    RemoteConfigService? remoteConfig,
  }) : _remoteConfig =
           remoteConfig ??
           (services.isRegistered<RemoteConfigService>()
               ? services<RemoteConfigService>()
               : null);

  final SubscriptionService subscriptions;
  final ProAccessService access;
  final ProSource source;
  final String? resumeRoute;
  final RemoteConfigService? _remoteConfig;
  final selectedPeriod = SubscriptionPeriod.yearly.obs;
  final hasUserAction = false.obs;
  Worker? _proWorker;

  bool get isWeekYearVariant => _remoteConfig?.proPaywallWeekYear.value ?? true;

  String get variantName => isWeekYearVariant ? 'week_year' : 'month';

  SubscriptionPeriod get activePurchasePeriod =>
      isWeekYearVariant ? selectedPeriod.value : SubscriptionPeriod.monthly;

  SubscriptionPlan get selectedPlan =>
      subscriptions.planFor(activePurchasePeriod) ??
      (isWeekYearVariant
          ? subscriptions.yearlyPlan
          : subscriptions.monthlyPlan);

  @override
  void onInit() {
    super.onInit();
    _logEvent('paywall_view', {'variant': variantName, 'source': source.name});
    _proWorker = ever<bool>(subscriptions.isPro, (isPro) {
      if (isPro && Get.currentRoute == '/pro') {
        final route = resumeRoute;
        if (route != null && route.isNotEmpty) {
          Get.offNamed<void>(route);
        } else {
          Get.back<void>();
        }
      }
    });
  }

  void select(SubscriptionPeriod period) {
    if (!subscriptions.purchasePending.value) selectedPeriod.value = period;
  }

  Future<void> purchase() async {
    hasUserAction.value = true;
    final period = activePurchasePeriod;
    _logEvent('paywall_purchase_click', {
      'variant': variantName,
      'period': period.name,
      'source': source.name,
    });
    await subscriptions.purchase(period);
  }

  Future<void> restore() async {
    hasUserAction.value = true;
    await subscriptions.restore();
  }

  Future<void> close() {
    _logEvent('paywall_close', {'variant': variantName, 'source': source.name});
    return access.closePaywall(source);
  }

  void _logEvent(String name, Map<String, Object?> params) {
    if (services.isRegistered<AnalyticsService>()) {
      services<AnalyticsService>().logEvent(name, params);
    }
  }

  @override
  void onClose() {
    _proWorker?.dispose();
    super.onClose();
  }
}
