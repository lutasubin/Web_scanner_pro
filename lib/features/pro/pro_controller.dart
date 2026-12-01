import 'package:get/get.dart';

import '../../core/purchases/pro_access_service.dart';
import '../../core/purchases/subscription_plan.dart';
import '../../core/purchases/subscription_service.dart';

class ProController extends GetxController {
  ProController(
    this.subscriptions,
    this.access, {
    required this.source,
    this.resumeRoute,
  });

  final SubscriptionService subscriptions;
  final ProAccessService access;
  final ProSource source;
  final String? resumeRoute;
  final selectedPeriod = SubscriptionPeriod.yearly.obs;
  final hasUserAction = false.obs;
  Worker? _proWorker;

  SubscriptionPlan get selectedPlan =>
      subscriptions.planFor(selectedPeriod.value) ?? subscriptions.yearlyPlan;

  @override
  void onInit() {
    super.onInit();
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
    await subscriptions.purchase(selectedPeriod.value);
  }

  Future<void> restore() async {
    hasUserAction.value = true;
    await subscriptions.restore();
  }

  Future<void> close() => access.closePaywall(source);

  @override
  void onClose() {
    _proWorker?.dispose();
    super.onClose();
  }
}
