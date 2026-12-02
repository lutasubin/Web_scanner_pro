import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:get/get.dart';

import 'app.dart';
import 'core/ads/ad_service.dart';
import 'core/ads/remote_config_service.dart';
import 'core/analytics/analytics_service.dart';
import 'core/di/di.dart';
import 'core/localization/app_translations.dart';
import 'core/repositories/preferences_repository.dart';
import 'core/purchases/subscription_service.dart';
import 'firebase_options.dart';

void main() {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Synchronously register lazy singletons (0ms) and immediately launch UI without any await.
  registerLazyDependencies();
  // Billing updates must be observed before the first frame so no purchase
  // result delivered during startup is missed.
  services<SubscriptionService>().startListening();
  runApp(const WebScannerApp());

  // Defer heavy SDK initializations until after the first Flutter frame so
  // Android SurfaceCreated and splash rendering finish without main-thread contention.
  unawaited(_loadPreferencesInBackground());
  widgetsBinding.addPostFrameCallback((_) {
    unawaited(_initFirebaseAndRemoteConfig());
    unawaited(_initPurchasesAndAds());
  });
}

Future<void> _loadPreferencesInBackground() async {
  try {
    final prefs = services<PreferencesRepository>();
    await prefs.load();
    final code = prefs.value.value.languageCode;
    if (supportedAppLocales.contains(code) &&
        Get.locale?.languageCode != code) {
      await Get.updateLocale(Locale(code));
    }
  } catch (_) {
    services<PreferencesRepository>().initializationError =
        'Không đọc được cài đặt. Ứng dụng đang dùng giá trị mặc định.';
  }
}

Future<void> _initFirebaseAndRemoteConfig() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (services.isRegistered<AnalyticsService>()) {
      unawaited(services<AnalyticsService>().flushPending());
    }
    await services<RemoteConfigService>().init();
  } catch (_) {}
}

Future<void> _initPurchasesAndAds() async {
  try {
    await services<SubscriptionService>().initialize();
    await services<AdService>().init();
  } catch (_) {}
}
