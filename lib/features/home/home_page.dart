import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/ads/ad_service.dart';
import '../../core/ads/remote_config_service.dart';
import '../../core/ads/widgets/app_banner_ad.dart';
import '../../core/ads/widgets/app_native_ad.dart';
import '../../core/ads/widgets/exit_app_dialog.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/di/di.dart';
import '../../core/router/app_routes.dart';
import '../../core/purchases/pro_access_service.dart';
import '../../core/purchases/subscription_service.dart';
import '../../core/services/rate_prompt_service.dart';
import '../help/how_to_use_page.dart';
import '../sessions/web_session.dart';
import 'feature_card.dart';
import 'home_controller.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const Duration _bannerRefreshCooldown = Duration(seconds: 45);

  late final HomeController controller;
  int _bannerVisitCount = 0;
  DateTime? _lastBannerRefreshAt;

  @override
  void initState() {
    super.initState();
    if (services.isRegistered<AnalyticsService>()) {
      services<AnalyticsService>().logEvent('MainPage');
    }
    if (services.isRegistered<AdService>()) {
      services<AdService>().onEnteredHome();
    }
    _lastBannerRefreshAt = DateTime.now();
    WidgetsBinding.instance.addObserver(this);
    controller = Get.find<HomeController>();
    controller.load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !services.isRegistered<ProAccessService>()) return;
      _proAccess.showLaunchPaywallOnce();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      controller.load();
      if (mounted && services.isRegistered<RatePromptService>()) {
        services<RatePromptService>().onReturnedFromWebSession(context);
      }
    }
  }

  void _bumpBannerVisit() {
    if (!mounted) return;
    final now = DateTime.now();
    final last = _lastBannerRefreshAt;
    if (last != null && now.difference(last) < _bannerRefreshCooldown) {
      return;
    }
    _lastBannerRefreshAt = now;
    setState(() => _bannerVisitCount++);
  }

  Future<void> _openAccounts() async {
    await Get.toNamed<void>(AppRoutes.sessions);
    _bumpBannerVisit();
    await controller.load();
  }

  Future<void> _openSettings() async {
    await Get.toNamed<void>(AppRoutes.settings);
    _bumpBannerVisit();
  }

  ProAccessService get _proAccess => services<ProAccessService>();

  Future<void> _openPro() => _proAccess.openPaywall(ProSource.home);

  Future<void> _openDeletedMessages() async {
    if (!_proAccess.isPro) {
      await _proAccess.openPaywall(ProSource.deletedMessages);
    }
    if (!mounted) return;
    await Get.toNamed<void>(AppRoutes.history);
    _bumpBannerVisit();
    if (mounted && services.isRegistered<RatePromptService>()) {
      await services<RatePromptService>().consumePendingReturnAction(context);
    }
  }

  Future<void> _openSession(String id) async {
    if (!controller.canUseSession(id)) {
      await _proAccess.openPaywall(ProSource.secondAccount);
      return;
    }
    await controller.openSession(id);
  }

  Future<void> _openActiveSession() async {
    final session = controller.activeSession;
    if (session != null && !controller.canUseSession(session.id)) {
      await _proAccess.openPaywall(ProSource.secondAccount);
      return;
    }
    await controller.openActive();
  }

  Future<void> _navigateWithInterstitial({
    required String trigger,
    required bool Function(RemoteConfigService rc) flagSelector,
    required String route,
  }) async {
    if (services.isRegistered<AdService>() &&
        services.isRegistered<RemoteConfigService>()) {
      final adService = services<AdService>();
      final rc = services<RemoteConfigService>();
      await adService.showInterstitial(
        trigger: trigger,
        configOn: flagSelector(rc),
      );
    }
    await Get.toNamed<void>(route);
    _bumpBannerVisit();
    if (mounted && services.isRegistered<RatePromptService>()) {
      await services<RatePromptService>().consumePendingReturnAction(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) {
        showExitAppDialog(context);
      }
    },
    child: Obx(
      () => HomeDashboard(
        sessions: controller.sessions.toList(),
        activeSession: controller.activeSession,
        loading: controller.busy.value,
        error: controller.error.value,
        showHandCoachmark: controller.showHandCoachmark.value,
        onDismissHandCoachmark: controller.dismissHandCoachmark,
        bannerPlacement: 'home_banner_$_bannerVisitCount',
        onSettings: _openSettings,
        isPro: services<SubscriptionService>().isPro.value,
        onPro: _openPro,
        onAccount: _openActiveSession,
        onSelectSession: _openSession,
        onAccountManagement: _openAccounts,
        onDualApp: _openActiveSession,
        onDeletedMessages: _openDeletedMessages,
        onDownloads: () => _navigateWithInterstitial(
          trigger: 'downloads_into',
          flagSelector: (rc) => rc.interFilesInto.value,
          route: AppRoutes.files,
        ),
        onStatusSaver: () => _navigateWithInterstitial(
          trigger: 'status_into',
          flagSelector: (rc) => rc.interStatusInto.value,
          route: AppRoutes.statuses,
        ),
        onDirectChat: () => _navigateWithInterstitial(
          trigger: 'directChat_into',
          flagSelector: (rc) => rc.interDirectChatInto.value,
          route: AppRoutes.directChat,
        ),
        onHowToUse: () => showHowToUseBottomSheet(context),
      ),
    ),
  );
}

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({
    super.key,
    this.sessions = const <WebSession>[],
    required this.activeSession,
    required this.loading,
    required this.error,
    required this.onSettings,
    required this.onAccount,
    this.onSelectSession,
    required this.onAccountManagement,
    required this.onDualApp,
    required this.onDeletedMessages,
    required this.onDownloads,
    required this.onStatusSaver,
    required this.onDirectChat,
    required this.onHowToUse,
    this.showHandCoachmark = false,
    this.onDismissHandCoachmark,
    this.bannerPlacement = 'home_banner',
    this.isPro = false,
    this.onPro,
  });

  final List<WebSession> sessions;
  final WebSession? activeSession;
  final bool loading;
  final String error;
  final VoidCallback onSettings;
  final VoidCallback onAccount;
  final ValueChanged<String>? onSelectSession;
  final VoidCallback onAccountManagement;
  final VoidCallback onDualApp;
  final VoidCallback onDeletedMessages;
  final VoidCallback onDownloads;
  final VoidCallback onStatusSaver;
  final VoidCallback onDirectChat;
  final VoidCallback onHowToUse;
  final bool showHandCoachmark;
  final VoidCallback? onDismissHandCoachmark;
  final String bannerPlacement;
  final bool isPro;
  final VoidCallback? onPro;

  List<WebSession> get _effectiveSessions {
    if (sessions.isNotEmpty) return sessions;
    if (activeSession != null) return [activeSession!];
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final accountList = _effectiveSessions;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  sliver: SliverList.list(
                    children: [
                      _HomeHeader(
                        onSettings: onSettings,
                        isPro: isPro,
                        onPro: onPro,
                      ),
                      if (loading) ...[
                        const SizedBox(height: 4),
                        const LinearProgressIndicator(minHeight: 2),
                      ],
                      if (error.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      if (accountList.isNotEmpty) ...[
                        SizedBox(
                          height: 96,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: accountList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final item = accountList[index];
                              return _AccountPreviewCard(
                                key: index == 0
                                    ? const Key('active-account')
                                    : Key('account-${item.id}'),
                                name: item.name,
                                paletteIndex: index,
                                locked: !isPro && index >= 1,
                                onTap: () {
                                  if (onSelectSession != null) {
                                    onSelectSession!(item.id);
                                  } else {
                                    onAccount();
                                  }
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 13),
                        _AccountManagementCard(onTap: onAccountManagement),
                        const SizedBox(height: 17),
                      ],
                      _DualAppBanner(
                        onTap: onDualApp,
                        showHandCoachmark: showHandCoachmark,
                        onDismissHandCoachmark: onDismissHandCoachmark,
                      ),
                      const SizedBox(height: 17),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220,
                              mainAxisExtent: 104,
                              mainAxisSpacing: 15,
                              crossAxisSpacing: 15,
                            ),
                        children: [
                          FeatureCard(
                            key: const Key('deleted-messages'),
                            icon: Icons.delete_outline_rounded,
                            title: 'deleted_messages'.tr,
                            onTap: onDeletedMessages,
                          ),
                          FeatureCard(
                            key: const Key('downloads'),
                            icon: Icons.create_new_folder_outlined,
                            title: 'downloads'.tr,
                            onTap: onDownloads,
                          ),
                          FeatureCard(
                            key: const Key('status-saver'),
                            icon: Icons.downloading_outlined,
                            title: 'status_saver'.tr,
                            onTap: onStatusSaver,
                          ),
                          FeatureCard(
                            key: const Key('direct-chat'),
                            icon: Icons.sms_outlined,
                            title: 'direct_chat'.tr,
                            onTap: onDirectChat,
                          ),
                          FeatureCard(
                            key: const Key('how-to-use'),
                            icon: Icons.help_outline_rounded,
                            title: 'how_to_use'.tr,
                            onTap: onHowToUse,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: services.isRegistered<RemoteConfigService>()
          ? Obx(() {
              final rc = services<RemoteConfigService>();
              if (rc.nativeHomeCollabStyle.value > 0) {
                return SafeArea(
                  top: false,
                  child: AppNativeAd(
                    placement: 'home_collab',
                    styleRx: rc.nativeHomeCollabStyle,
                  ),
                );
              }
              return AppBannerAd(
                placement: bannerPlacement,
                enabledFlag: rc.bannerHomeEnabled,
                collapsibleFlag: rc.bannerHomeCollapsible,
              );
            })
          : null,
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.onSettings,
    required this.isPro,
    this.onPro,
  });

  final VoidCallback onSettings;
  final bool isPro;
  final VoidCallback? onPro;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Web Scanner',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
        _ProHeaderBadge(isPro: isPro, onTap: onPro),
        const SizedBox(width: 4),
        IconButton(
          key: const Key('settings'),
          tooltip: 'settings_tooltip'.tr,
          onPressed: onSettings,
          icon: const Icon(Icons.settings_outlined, size: 25),
        ),
      ],
    ),
  );
}

class _ProHeaderBadge extends StatefulWidget {
  const _ProHeaderBadge({required this.isPro, this.onTap});

  final bool isPro;
  final VoidCallback? onTap;

  @override
  State<_ProHeaderBadge> createState() => _ProHeaderBadgeState();
}

class _ProHeaderBadgeState extends State<_ProHeaderBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = widget.isPro
        ? const Color(0xFF08B860)
        : const Color(0xFFD4AC37);
    final fillColor = widget.isPro
        ? const Color(0xFFEAFBF2)
        : const Color(0xFFFFFDF6);
    final accentColor = widget.isPro
        ? const Color(0xFF087A47)
        : const Color(0xFFC89D24);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('home-pro'),
        borderRadius: BorderRadius.circular(999),
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            children: [
              Container(
                height: 31,
                padding: const EdgeInsets.fromLTRB(3, 2, 10, 2),
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: borderColor, width: 1.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 23,
                      height: 23,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: fillColor,
                        border: Border.all(color: borderColor, width: 1.5),
                      ),
                      child: Center(
                        child: CustomPaint(
                          size: const Size(13, 10),
                          painter: _CrownPainter(color: accentColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'PRO',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.isPro)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _shimmerCtrl,
                      builder: (context, _) {
                        final t = _shimmerCtrl.value;
                        final dx = -1.6 + t * 3.2;
                        return FractionalTranslation(
                          translation: Offset(dx, 0),
                          child: Transform.rotate(
                            angle: 0.38,
                            child: Container(
                              width: 18,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0x00FFFFFF),
                                    Color(0x99FFFFFF),
                                    Color(0x00FFFFFF),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.10, h * 0.88)
      ..lineTo(w * 0.04, h * 0.28)
      ..lineTo(w * 0.32, h * 0.54)
      ..lineTo(w * 0.50, h * 0.14)
      ..lineTo(w * 0.68, h * 0.54)
      ..lineTo(w * 0.96, h * 0.28)
      ..lineTo(w * 0.90, h * 0.88)
      ..close();
    canvas.drawPath(path, paint);

    // Small dots at the three crown peaks
    canvas.drawCircle(Offset(w * 0.05, h * 0.22), w * 0.065, paint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.10), w * 0.075, paint);
    canvas.drawCircle(Offset(w * 0.95, h * 0.22), w * 0.065, paint);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AccountPreviewCard extends StatelessWidget {
  const _AccountPreviewCard({
    super.key,
    required this.name,
    required this.onTap,
    this.paletteIndex = 0,
    this.locked = false,
  });

  final String name;
  final VoidCallback onTap;
  final int paletteIndex;
  final bool locked;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    height: 96,
    child: Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ProfileIcon(paletteIndex: paletteIndex),
                  if (locked)
                    const Positioned(
                      right: -5,
                      bottom: -3,
                      child: CircleAvatar(
                        radius: 8,
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.lock_rounded,
                          size: 12,
                          color: Color(0xFF08A85C),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Align(
                  alignment: Alignment.center,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AccountManagementCard extends StatelessWidget {
  const _AccountManagementCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Card(
      child: InkWell(
        key: const Key('account-management'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            children: [
              const Icon(Icons.group_outlined, size: 25),
              const SizedBox(width: 15),
              Expanded(
                child: Text(
                  'account_management'.tr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, size: 26),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DualAppBanner extends StatefulWidget {
  const _DualAppBanner({
    required this.onTap,
    this.showHandCoachmark = false,
    this.onDismissHandCoachmark,
  });

  final VoidCallback onTap;
  final bool showHandCoachmark;
  final VoidCallback? onDismissHandCoachmark;

  @override
  State<_DualAppBanner> createState() => _DualAppBannerState();
}

class _DualAppBannerState extends State<_DualAppBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Material(
        color: const Color(0xFF08C567),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('dual-app'),
          onTap: widget.onTap,
          child: SizedBox(
            height: 94,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              'Dual App',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  color: Colors.black,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Flexible(
                                child: Text(
                                  'WA & Business',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.qr_code_2_rounded,
                    color: Color(0xFF009C55),
                    size: 72,
                  ),
                  const SizedBox(width: 13),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (widget.showHandCoachmark)
        Positioned(
          right: 12,
          bottom: -18,
          child: GestureDetector(
            key: const Key('home-hand-coachmark'),
            onTap: widget.onTap,
            child: AnimatedBuilder(
              animation: _pulseCtrl,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, -6 * _pulseCtrl.value),
                child: child,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1F1D),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'clone_hint'.tr,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.onDismissHandCoachmark != null) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: widget.onDismissHandCoachmark,
                            child: const Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Image.asset(
                    'assets/images/ic_hand.webp',
                    width: 44,
                    height: 44,
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class ProfileIcon extends StatelessWidget {
  const ProfileIcon({super.key, this.filled = false, this.paletteIndex = 0});

  final bool filled;
  final int paletteIndex;

  static const _palettes = <(Color, Color)>[
    (Color(0xFF08C567), Color(0xFFE7FAF0)),
    (Color(0xFFDF871B), Color(0xFFFCF1E3)),
    (Color(0xFFB7477D), Color(0xFFF9EAF1)),
    (Color(0xFF4772B7), Color(0xFFEAF0F9)),
    (Color(0xFF6F47B7), Color(0xFFEFEAF9)),
  ];

  @override
  Widget build(BuildContext context) {
    final (accent, paleBg) = _palettes[paletteIndex % _palettes.length];
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: filled ? const Color(0xFF08C567) : paleBg,
        shape: BoxShape.circle,
      ),
      child: Icon(
        filled ? Icons.person_add_alt_1_outlined : Icons.person_outline_rounded,
        color: filled ? Colors.white : accent,
        size: 21,
      ),
    );
  }
}
