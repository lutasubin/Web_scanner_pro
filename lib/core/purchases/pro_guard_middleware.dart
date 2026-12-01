import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../di/di.dart';
import '../router/app_routes.dart';
import 'pro_access_service.dart';
import 'subscription_service.dart';

class ProGuardMiddleware extends GetMiddleware {
  ProGuardMiddleware(this.source);

  final ProSource source;

  @override
  RouteSettings? redirect(String? route) {
    if (!services.isRegistered<SubscriptionService>() ||
        services<SubscriptionService>().isPro.value) {
      return null;
    }
    return RouteSettings(
      name: AppRoutes.pro,
      arguments: <String, String>{'source': source.name, 'resumeRoute': ?route},
    );
  }
}
