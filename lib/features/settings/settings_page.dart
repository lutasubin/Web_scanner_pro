import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/ads/ad_service.dart';
import '../../core/ads/remote_config_service.dart';
import '../../core/ads/widgets/app_banner_ad.dart';
import '../../core/di/di.dart';
import '../../core/platform/app_platform.dart';
import '../../core/purchases/pro_access_service.dart';
import '../../core/purchases/subscription_service.dart';
import '../../core/repositories/preferences_repository.dart';
import '../../core/router/app_routes.dart';
import '../../core/widgets/rate_app_dialog.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _kPrivacyPolicyUrl =
      'https://sites.google.com/view/wawebsanner/trang-ch%E1%BB%A7';

  int _localRatedStars = 0;

  int get _ratedStars => services.isRegistered<PreferencesRepository>()
      ? services<PreferencesRepository>().value.value.ratedStars
      : _localRatedStars;

  Future<void> _saveRatedStars(int stars) async {
    _localRatedStars = stars;
    if (services.isRegistered<PreferencesRepository>()) {
      try {
        await services<PreferencesRepository>().update({'ratedStars': stars});
      } catch (_) {}
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _showRateApp(BuildContext context) async {
    await showRateAppDialog(
      context,
      initialStars: _ratedStars,
      onRated: _saveRatedStars,
    );
  }

  Future<void> _shareApp(BuildContext context) async {
    try {
      await SharePlus.instance.share(ShareParams(text: kPlayStoreUrl));
    } on MissingPluginException {
      await Clipboard.setData(const ClipboardData(text: kPlayStoreUrl));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied Google Play link to clipboard!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    try {
      if (services.isRegistered<AdService>()) {
        services<AdService>().suppressNextHotOpen();
      }
      final platform = services.isRegistered<AppPlatform>()
          ? services<AppPlatform>()
          : AppPlatform();
      await platform.invoke<void>('openExternalUrl', const {
        'url': _kPrivacyPolicyUrl,
      });
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: _kPrivacyPolicyUrl));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied Privacy Policy link to clipboard!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openLanguagePage() async {
    await Get.toNamed<void>(
      AppRoutes.languages,
      arguments: const {'fromSplash': false},
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget buildContent() => Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      bottomNavigationBar: services.isRegistered<RemoteConfigService>()
          ? AppBannerAd(
              placement: 'settings_page',
              enabledFlag:
                  services<RemoteConfigService>().bannerSettingsEnabled,
              collapsibleFlag:
                  services<RemoteConfigService>().bannerSettingsCollapsible,
            )
          : null,
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6F8),
        title: Text(
          'settings'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              children: [
                _SettingRowCard(
                  key: const Key('settings-pro'),
                  icon: Icons.workspace_premium_rounded,
                  title: 'pro_title'.tr,
                  trailing:
                      services.isRegistered<SubscriptionService>() &&
                          services<SubscriptionService>().isPro.value
                      ? const _ProActiveBadge()
                      : null,
                  onTap: () => services<ProAccessService>().openPaywall(
                    ProSource.settings,
                  ),
                ),
                const SizedBox(height: 12),
                _SettingRowCard(
                  key: const Key('settings-language'),
                  icon: Icons.language_rounded,
                  title: 'language'.tr,
                  onTap: _openLanguagePage,
                ),
                const SizedBox(height: 12),
                _SettingRowCard(
                  key: const Key('settings-rate'),
                  icon: Icons.star_outline_rounded,
                  title: 'rate_app'.tr,
                  trailing: _ratedStars > 0
                      ? _RatedStarsBadge(stars: _ratedStars)
                      : null,
                  onTap: () => _showRateApp(context),
                ),
                const SizedBox(height: 12),
                _SettingRowCard(
                  key: const Key('settings-share'),
                  icon: Icons.share_outlined,
                  title: 'share_app'.tr,
                  onTap: () => _shareApp(context),
                ),
                const SizedBox(height: 12),
                _SettingRowCard(
                  key: const Key('settings-privacy'),
                  icon: Icons.verified_user_outlined,
                  title: 'privacy_policy'.tr,
                  onTap: () => _openPrivacyPolicy(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (services.isRegistered<PreferencesRepository>()) {
      return Obx(() {
        final prefs = services<PreferencesRepository>().value.value;
        final _ = (prefs.languageCode, prefs.ratedStars);
        if (services.isRegistered<SubscriptionService>()) {
          services<SubscriptionService>().isPro.value;
        }
        return buildContent();
      });
    }
    return buildContent();
  }
}

class _ProActiveBadge extends StatelessWidget {
  const _ProActiveBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFDDF8E9),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      'pro_active'.tr,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        color: Color(0xFF087A47),
      ),
    ),
  );
}

class _RatedStarsBadge extends StatelessWidget {
  const _RatedStarsBadge({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('settings-rate-badge'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF6E5),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF5A623)),
        const SizedBox(width: 3),
        Text(
          '$stars',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Color(0xFFD98A00),
          ),
        ),
      ],
    ),
  );
}

class _SettingRowCard extends StatelessWidget {
  const _SettingRowCard({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 62,
    child: Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7FAF0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 21, color: const Color(0xFF08C567)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1C1F1D),
                  ),
                ),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
              const Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: Color(0xFF8C9690),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
