import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:web_scanner_pro/core/purchases/billing_gateway.dart';

class FakeBillingGateway implements BillingGateway {
  final controller = StreamController<List<PurchaseDetails>>.broadcast(
    sync: true,
  );

  bool available = true;
  bool launchResult = true;
  List<ProductDetails> products = <ProductDetails>[];
  List<String> notFoundIds = <String>[];
  List<PurchaseDetails> restoreSnapshot = <PurchaseDetails>[];
  ProductDetails? purchasedProduct;
  final completedPurchases = <PurchaseDetails>[];
  int availabilityCalls = 0;
  int restoreCalls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<bool> isAvailable() async {
    availabilityCalls++;
    return available;
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> productIds,
  ) async => ProductDetailsResponse(
    productDetails: products,
    notFoundIDs: notFoundIds,
  );

  @override
  Future<bool> buySubscription(ProductDetails productDetails) async {
    purchasedProduct = productDetails;
    return launchResult;
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    controller.add(restoreSnapshot);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchaseDetails) async {
    completedPurchases.add(purchaseDetails);
  }

  void emit(List<PurchaseDetails> purchases) => controller.add(purchases);

  Future<void> dispose() => controller.close();
}
