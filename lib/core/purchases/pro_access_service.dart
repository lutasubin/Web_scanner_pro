import 'dart:async';

import 'package:get/get.dart';

import '../ads/ad_service.dart';
import '../ads/remote_config_service.dart';
import '../router/app_routes.dart';
import 'subscription_service.dart';

enum ProSource {
  launch,
  home,
  settings,
  deletedMessages,
  statusSaver,
  secondAccount;

  static ProSource fromValue(Object? value) {
    final raw = value is Map ? value['source']?.toString() : value?.toString();
    for (final source in values) {
      if (source.name == raw) return source;
    }
    return ProSource.home;
  }
}

class ProAccessService {
  ProAccessService(this._subscriptions, this._ads, this._remoteConfig);

  final SubscriptionService _subscriptions;
  final AdService _ads;
  final RemoteConfigService _remoteConfig;
  Future<void>? _pendingCloseAd;
  bool _launchPaywallShown = false;

  bool get isPro => _subscriptions.isPro.value;

  Future<bool> ensurePro(ProSource source) async {
    if (isPro) return true;
    await openPaywall(source);
    return isPro;
  }

  Future<void> showLaunchPaywallOnce() async {
    if (_launchPaywallShown || isPro || Get.testMode) return;
    _launchPaywallShown = true;
    await openPaywall(ProSource.launch);
  }

  Future<bool> openPaywall(ProSource source) async {
    if (Get.currentRoute == AppRoutes.pro) return isPro;
    _pendingCloseAd = null;
    await Get.toNamed<void>(AppRoutes.pro, arguments: source.name);
    final pending = _pendingCloseAd;
    _pendingCloseAd = null;
    if (pending != null) {
      await pending;
    }
    return isPro;
  }

  Future<void> closePaywall(ProSource source) async {
    final adFuture = _showCloseAdIfFree(source);
    _pendingCloseAd = adFuture;
    if (Get.currentRoute == AppRoutes.pro) {
      Get.back<void>();
    }
    await adFuture;
  }

  Future<void> _showCloseAdIfFree(ProSource source) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!isPro) {
      await _ads.showInterstitial(
        trigger: 'pro_close_${source.name}',
        configOn: _remoteConfig.interPaywallClose.value,
        ignoreCooldown: true,
      );
    }
  }
}
