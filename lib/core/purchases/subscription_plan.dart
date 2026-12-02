import 'package:in_app_purchase/in_app_purchase.dart';

enum SubscriptionPeriod { weekly, monthly, yearly }

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.period,
    required this.productId,
    required this.displayPrice,
    required this.rawPrice,
    required this.currencyCode,
    this.productDetails,
    this.trialDays = 0,
    this.fromStore = false,
  });

  final SubscriptionPeriod period;
  final String productId;
  final String displayPrice;
  final double rawPrice;
  final String currencyCode;
  final ProductDetails? productDetails;
  final int trialDays;
  final bool fromStore;

  bool get isPurchasable => productDetails != null && productId.isNotEmpty;
  bool get hasThreeDayTrial => trialDays == 3;
}
