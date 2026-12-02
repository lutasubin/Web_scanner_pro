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
      final service = SubscriptionService(
        gateway,
        config: const SubscriptionConfig(
          weeklyProductId: '',
          monthlyProductId: '',
          yearlyProductId: '',
        ),
      );

      await service.initialize();

      expect(service.entitlementKnown.value, isTrue);
      expect(service.error.value, 'purchase_not_configured');
      expect(service.weeklyPlan.displayPrice, r'US$4.99');
      expect(service.weeklyPlan.hasThreeDayTrial, isTrue);
      expect(service.monthlyPlan.displayPrice, r'US$9.99');
      expect(service.monthlyPlan.hasThreeDayTrial, isTrue);
      expect(service.monthlyCompareDisplayPrice, r'US$20');
      expect(service.yearlyPlan.displayPrice, r'US$19.99');
      expect(service.yearlyPlan.hasThreeDayTrial, isFalse);
      expect(service.yearlySavingsPercent, 92);
      expect(gateway.availabilityCalls, 0);

      service.dispose();
      await gateway.dispose();
    },
  );

  test(
    'default config queries week (3day-free trial) and year (no trial) and formats VND',
    () async {
      final gateway = FakeBillingGateway();
      final weeklyWrapper = ProductDetailsWrapper(
        description: 'Weekly Pro',
        name: 'Weekly Pro',
        productId: 'week',
        productType: ProductType.subs,
        title: 'Weekly Pro',
        subscriptionOfferDetails: const [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'week',
            offerId: null,
            offerTags: <String>[],
            offerIdToken: 'week-base-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1W',
                formattedPrice: '103.000 ₫',
                priceAmountMicros: 103000000000,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'week',
            offerId: '3day-free',
            offerTags: <String>[],
            offerIdToken: 'week-trial-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 1,
                billingPeriod: 'P3D',
                formattedPrice: '0 ₫',
                priceAmountMicros: 0,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.finiteRecurring,
              ),
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1W',
                formattedPrice: '103.000 ₫',
                priceAmountMicros: 103000000000,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
        ],
      );
      final monthlyWrapper = ProductDetailsWrapper(
        description: 'Monthly Pro',
        name: 'Monthly Pro',
        productId: 'month',
        productType: ProductType.subs,
        title: 'Monthly Pro',
        subscriptionOfferDetails: const [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'month',
            offerId: null,
            offerTags: <String>[],
            offerIdToken: 'month-base-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1M',
                formattedPrice: '250.000 ₫',
                priceAmountMicros: 250000000000,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'month',
            offerId: '3day-free',
            offerTags: <String>[],
            offerIdToken: 'month-trial-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 1,
                billingPeriod: 'P3D',
                formattedPrice: '0 ₫',
                priceAmountMicros: 0,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.finiteRecurring,
              ),
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1M',
                formattedPrice: '250.000 ₫',
                priceAmountMicros: 250000000000,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
        ],
      );
      final yearlyWrapper = ProductDetailsWrapper(
        description: 'Yearly Pro',
        name: 'Yearly Pro',
        productId: 'year',
        productType: ProductType.subs,
        title: 'Yearly Pro',
        subscriptionOfferDetails: const [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'year',
            offerId: null,
            offerTags: <String>[],
            offerIdToken: 'year-base-token',
            pricingPhases: [
              PricingPhaseWrapper(
                billingCycleCount: 0,
                billingPeriod: 'P1Y',
                formattedPrice: '648.000 ₫',
                priceAmountMicros: 648000000000,
                priceCurrencyCode: 'VND',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
        ],
      );
      gateway.products = [
        ...GooglePlayProductDetails.fromProductDetails(weeklyWrapper),
        ...GooglePlayProductDetails.fromProductDetails(monthlyWrapper),
        ...GooglePlayProductDetails.fromProductDetails(yearlyWrapper),
      ];
      final service = SubscriptionService(gateway);

      await service.initialize();

      expect(service.weeklyPlan.productId, 'week');
      expect(service.weeklyPlan.displayPrice, '103.000 ₫');
      expect(service.weeklyPlan.hasThreeDayTrial, isTrue);
      expect(service.monthlyPlan.productId, 'month');
      expect(service.monthlyPlan.displayPrice, '250.000 ₫');
      expect(service.monthlyPlan.hasThreeDayTrial, isTrue);
      expect(service.monthlyCompareDisplayPrice, '500.000 ₫');
      expect(service.yearlyPlan.productId, 'year');
      expect(service.yearlyPlan.displayPrice, '648.000 ₫');
      expect(service.yearlyPlan.hasThreeDayTrial, isFalse);
      expect(service.yearlySavingsPercent, 88);
      expect(service.yearlyWeeklyEquivalent, '12.462 ₫');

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
