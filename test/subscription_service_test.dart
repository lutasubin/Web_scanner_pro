import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:web_scanner_pro/core/purchases/subscription_config.dart';
import 'package:web_scanner_pro/core/purchases/subscription_plan.dart';
import 'package:web_scanner_pro/core/purchases/subscription_service.dart';

import 'helpers/fake_billing_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'blank product IDs keep preview prices and never query the store',
    () async {
      final gateway = FakeBillingGateway();
      final service = SubscriptionService(gateway);

      await service.initialize();

      expect(service.entitlementKnown.value, isTrue);
      expect(service.error.value, 'purchase_not_configured');
      expect(service.weeklyPlan.displayPrice, r'US$5');
      expect(service.yearlyPlan.displayPrice, r'US$20');
      expect(service.yearlySavingsPercent, 92);
      expect(gateway.availabilityCalls, 0);

      service.dispose();
      await gateway.dispose();
    },
  );

  test(
    'uses paid renewal price from a three-day Google Play trial offer',
    () async {
      final gateway = FakeBillingGateway();
      final weeklyWrapper = ProductDetailsWrapper(
        description: 'Weekly Pro',
        name: 'Weekly Pro',
        productId: 'pro_weekly',
        productType: ProductType.subs,
        title: 'Weekly Pro',
        subscriptionOfferDetails: const [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'weekly',
            offerId: 'trial-3d',
            offerTags: <String>[],
            offerIdToken: 'trial-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 1,
                billingPeriod: 'P3D',
                formattedPrice: r'$0.00',
                priceAmountMicros: 0,
                priceCurrencyCode: 'USD',
                recurrenceMode: RecurrenceMode.finiteRecurring,
              ),
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1W',
                formattedPrice: r'$5.00',
                priceAmountMicros: 5000000,
                priceCurrencyCode: 'USD',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
        ],
      );
      gateway.products = [
        ...GooglePlayProductDetails.fromProductDetails(weeklyWrapper),
        ProductDetails(
          id: 'pro_yearly',
          title: 'Yearly Pro',
          description: 'Yearly Pro',
          price: r'$20.00',
          rawPrice: 20,
          currencyCode: 'USD',
          currencySymbol: r'$',
        ),
      ];
      final service = SubscriptionService(
        gateway,
        config: const SubscriptionConfig(
          weeklyProductId: 'pro_weekly',
          yearlyProductId: 'pro_yearly',
        ),
      );

      await service.initialize();

      expect(service.weeklyPlan.displayPrice, r'$5.00');
      expect(service.weeklyPlan.rawPrice, 5);
      expect(service.weeklyPlan.hasThreeDayTrial, isTrue);

      service.dispose();
      await gateway.dispose();
    },
  );

  test(
    'purchased subscription grants Pro and completes the purchase',
    () async {
      final gateway = FakeBillingGateway();
      final weekly = ProductDetails(
        id: 'pro_weekly',
        title: 'Weekly Pro',
        description: 'Weekly Pro',
        price: r'$5.00',
        rawPrice: 5,
        currencyCode: 'USD',
      );
      gateway.products = [
        weekly,
        ProductDetails(
          id: 'pro_yearly',
          title: 'Yearly Pro',
          description: 'Yearly Pro',
          price: r'$20.00',
          rawPrice: 20,
          currencyCode: 'USD',
        ),
      ];
      final service = SubscriptionService(
        gateway,
        config: const SubscriptionConfig(
          weeklyProductId: 'pro_weekly',
          yearlyProductId: 'pro_yearly',
        ),
      );
      await service.initialize();

      expect(await service.purchase(SubscriptionPeriod.weekly), isTrue);
      expect(gateway.purchasedProduct, same(weekly));
      expect(service.purchasePending.value, isTrue);

      final purchase = PurchaseDetails(
        purchaseID: 'purchase-1',
        productID: 'pro_weekly',
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local',
          serverVerificationData: 'server',
          source: 'google_play',
        ),
        transactionDate: '1',
        status: PurchaseStatus.purchased,
      )..pendingCompletePurchase = true;
      gateway.emit([purchase]);
      await Future<void>.delayed(Duration.zero);

      expect(service.isPro.value, isTrue);
      expect(service.purchasePending.value, isFalse);
      expect(gateway.completedPurchases, [purchase]);

      service.dispose();
      await gateway.dispose();
    },
  );

  test(
    'empty restore snapshot revokes the in-memory Pro entitlement',
    () async {
      final gateway = FakeBillingGateway();
      gateway.products = [
        ProductDetails(
          id: 'pro_weekly',
          title: 'Weekly Pro',
          description: 'Weekly Pro',
          price: r'$5.00',
          rawPrice: 5,
          currencyCode: 'USD',
        ),
        ProductDetails(
          id: 'pro_yearly',
          title: 'Yearly Pro',
          description: 'Yearly Pro',
          price: r'$20.00',
          rawPrice: 20,
          currencyCode: 'USD',
        ),
      ];
      final service = SubscriptionService(
        gateway,
        config: const SubscriptionConfig(
          weeklyProductId: 'pro_weekly',
          yearlyProductId: 'pro_yearly',
        ),
      );
      gateway.restoreSnapshot = [
        PurchaseDetails(
          purchaseID: 'active',
          productID: 'pro_yearly',
          verificationData: PurchaseVerificationData(
            localVerificationData: 'local',
            serverVerificationData: 'server',
            source: 'google_play',
          ),
          transactionDate: '1',
          status: PurchaseStatus.restored,
        ),
      ];
      await service.initialize();
      expect(service.isPro.value, isTrue);

      gateway.restoreSnapshot = [];
      await service.restore(userInitiated: false);
      expect(service.isPro.value, isFalse);

      service.dispose();
      await gateway.dispose();
    },
  );
}
