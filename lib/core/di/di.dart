import 'package:get_it/get_it.dart';

import '../ads/ad_service.dart';
import '../ads/remote_config_service.dart';
import '../analytics/analytics_service.dart';
import '../platform/app_platform.dart';
import '../purchases/billing_gateway.dart';
import '../purchases/pro_access_service.dart';
import '../purchases/subscription_service.dart';
import '../repositories/media_repository.dart';
import '../repositories/preferences_repository.dart';
import '../services/rate_prompt_service.dart';

final services = GetIt.instance;

void registerLazyDependencies({AppPlatform? platform}) {
  if (!services.isRegistered<AppPlatform>()) {
    services.registerLazySingleton<AppPlatform>(
      () => platform ?? AppPlatform(),
    );
  }
  if (!services.isRegistered<AnalyticsService>()) {
    services.registerLazySingleton<AnalyticsService>(AnalyticsService.new);
  }
  if (!services.isRegistered<MediaRepository>()) {
    services.registerLazySingleton(() => MediaRepository(services()));
  }
  if (!services.isRegistered<PreferencesRepository>()) {
    services.registerLazySingleton(() => PreferencesRepository(services()));
  }
  if (!services.isRegistered<RemoteConfigService>()) {
    services.registerLazySingleton<RemoteConfigService>(
      RemoteConfigService.new,
    );
  }
  if (!services.isRegistered<BillingGateway>()) {
    services.registerLazySingleton<BillingGateway>(NativeBillingGateway.new);
  }
  if (!services.isRegistered<SubscriptionService>()) {
    services.registerLazySingleton<SubscriptionService>(
      () => SubscriptionService(services<BillingGateway>()),
    );
  }
  if (!services.isRegistered<AdService>()) {
    services.registerLazySingleton<AdService>(
      () => AdService(
        services<RemoteConfigService>(),
        subscriptions: services<SubscriptionService>(),
      ),
    );
  }
  if (!services.isRegistered<ProAccessService>()) {
    services.registerLazySingleton<ProAccessService>(
      () => ProAccessService(
        services<SubscriptionService>(),
        services<AdService>(),
        services<RemoteConfigService>(),
      ),
    );
  }
  if (!services.isRegistered<RatePromptService>()) {
    services.registerLazySingleton<RatePromptService>(
      () => RatePromptService(services<PreferencesRepository>()),
    );
  }
}

Future<void> configureDependencies({AppPlatform? platform}) async {
  if (services.isRegistered<AppPlatform>()) await services.reset();
  registerLazyDependencies(platform: platform);
  try {
    await services<PreferencesRepository>().load();
  } catch (_) {
    services<PreferencesRepository>().initializationError =
        'Không đọc được cài đặt. Ứng dụng đang dùng giá trị mặc định.';
  }
}
