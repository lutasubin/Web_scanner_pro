class SubscriptionConfig {
  const SubscriptionConfig({
    this.weeklyProductId = 'week',
    this.monthlyProductId = 'month',
    this.yearlyProductId = 'year',
    this.weeklyBasePlanId = 'week',
    this.weeklyTrialOfferId = '3day-free',
    this.monthlyBasePlanId = 'month',
    this.monthlyTrialOfferId = '3day-free',
    this.yearlyBasePlanId = 'year',
    this.weeklyFallbackPrice = 4.99,
    this.monthlyFallbackPrice = 9.99,
    this.yearlyFallbackPrice = 19.99,
    this.privacyPolicyUrl =
        'https://sites.google.com/view/wawebsanner/trang-ch%E1%BB%A7',
    this.termsOfServiceUrl =
        'https://sites.google.com/view/term-of-service-web-scanner/trang-ch%E1%BB%A7',
  });

  /// Play Console subscription IDs, base plans, and trial offer IDs.
  final String weeklyProductId;
  final String monthlyProductId;
  final String yearlyProductId;
  final String weeklyBasePlanId;
  final String weeklyTrialOfferId;
  final String monthlyBasePlanId;
  final String monthlyTrialOfferId;
  final String yearlyBasePlanId;
  final double weeklyFallbackPrice;
  final double monthlyFallbackPrice;
  final double yearlyFallbackPrice;
  final String privacyPolicyUrl;
  final String termsOfServiceUrl;

  Set<String> get productIds => <String>{
    weeklyProductId.trim(),
    monthlyProductId.trim(),
    yearlyProductId.trim(),
  }..removeWhere((id) => id.isEmpty);

  bool get isStoreConfigured =>
      weeklyProductId.trim().isNotEmpty &&
      monthlyProductId.trim().isNotEmpty &&
      yearlyProductId.trim().isNotEmpty;
}
