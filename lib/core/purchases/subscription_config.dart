class SubscriptionConfig {
  const SubscriptionConfig({
    this.weeklyProductId = '',
    this.yearlyProductId = '',
    this.weeklyFallbackPrice = 5,
    this.yearlyFallbackPrice = 20,
    this.privacyPolicyUrl =
        'https://sites.google.com/view/wawebsanner/trang-ch%E1%BB%A7',
    this.termsOfServiceUrl = '',
  });

  /// Fill these two IDs after the subscriptions are created in Play Console.
  final String weeklyProductId;
  final String yearlyProductId;
  final double weeklyFallbackPrice;
  final double yearlyFallbackPrice;
  final String privacyPolicyUrl;
  final String termsOfServiceUrl;

  Set<String> get productIds =>
      <String>{weeklyProductId.trim(), yearlyProductId.trim()}
        ..removeWhere((id) => id.isEmpty);

  bool get isStoreConfigured =>
      weeklyProductId.trim().isNotEmpty && yearlyProductId.trim().isNotEmpty;
}
