import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

abstract class BillingGateway {
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<bool> isAvailable();

  Future<ProductDetailsResponse> queryProductDetails(Set<String> productIds);

  Future<bool> buySubscription(ProductDetails productDetails);

  Future<void> restorePurchases();

  Future<void> completePurchase(PurchaseDetails purchaseDetails);
}

class NativeBillingGateway implements BillingGateway {
  NativeBillingGateway({InAppPurchase? store}) : _store = store;

  InAppPurchase? _store;

  InAppPurchase get store => _store ??= InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => store.purchaseStream;

  @override
  Future<bool> isAvailable() => store.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> productIds) =>
      store.queryProductDetails(productIds);

  @override
  Future<bool> buySubscription(ProductDetails productDetails) {
    final PurchaseParam purchaseParam;
    if (productDetails is GooglePlayProductDetails) {
      purchaseParam = GooglePlayPurchaseParam(
        productDetails: productDetails,
        offerToken: productDetails.offerToken,
      );
    } else {
      purchaseParam = PurchaseParam(productDetails: productDetails);
    }
    return store.buyNonConsumable(purchaseParam: purchaseParam);
  }

  @override
  Future<void> restorePurchases() => store.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchaseDetails) =>
      store.completePurchase(purchaseDetails);
}
