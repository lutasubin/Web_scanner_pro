import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/ads/ad_service.dart';
import '../../core/di/di.dart';
import '../../core/platform/app_platform.dart';
import '../../core/purchases/subscription_plan.dart';
import 'pro_controller.dart';

class ProPage extends StatefulWidget {
  const ProPage({
    super.key,
    this.closeDelay = const Duration(milliseconds: 2500),
  });

  final Duration closeDelay;

  @override
  State<ProPage> createState() => _ProPageState();
}

class _ProPageState extends State<ProPage> with SingleTickerProviderStateMixin {
  late final ProController controller = Get.find<ProController>();
  late final AnimationController _wiggleCtrl;
  Timer? _closeTimer;
  bool _showCloseButton = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _wiggleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    if (widget.closeDelay <= Duration.zero) {
      _showCloseButton = true;
    } else {
      _closeTimer = Timer(widget.closeDelay, () {
        if (mounted) setState(() => _showCloseButton = true);
      });
    }
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _wiggleCtrl.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (!_showCloseButton || _closing) return;
    _closing = true;
    await controller.close();
  }

  Future<void> _openExternal(String url, String missingMessage) async {
    if (url.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(missingMessage.tr)));
      return;
    }
    try {
      if (services.isRegistered<AdService>()) {
        services<AdService>().suppressNextHotOpen();
      }
      await services<AppPlatform>().invoke<void>('openExternalUrl', {
        'url': url,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('pro_link_copied'.tr)));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 360 ? 18.0 : 24.0;
            final artworkPadding = constraints.maxWidth < 360 ? 6.0 : 10.0;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 0, bottom: 16),
                  child: Obx(() {
                    final subscriptions = controller.subscriptions;
                    final isWeekYear = controller.isWeekYearVariant;
                    final week = subscriptions.weeklyPlan;
                    final month = subscriptions.monthlyPlan;
                    final year = subscriptions.yearlyPlan;
                    final selected = controller.selectedPeriod.value;
                    final pending = subscriptions.purchasePending.value;
                    final loading = subscriptions.loading.value;
                    final showFeedback = controller.hasUserAction.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Stack(
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                artworkPadding,
                                18,
                                artworkPadding,
                                0,
                              ),
                              child: AspectRatio(
                                aspectRatio: 792 / 512,
                                child: Image.asset(
                                  'assets/images/pro_image.png',
                                  key: const Key('pro-artwork'),
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              left: horizontalPadding - 12,
                              child: IgnorePointer(
                                ignoring: !_showCloseButton,
                                child: AnimatedOpacity(
                                  key: const Key('pro-close-opacity'),
                                  opacity: _showCloseButton ? 1 : 0,
                                  duration: const Duration(milliseconds: 250),
                                  child: IconButton(
                                    key: const Key('pro-close'),
                                    tooltip: MaterialLocalizations.of(
                                      context,
                                    ).closeButtonTooltip,
                                    onPressed: _close,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 26,
                                      color: Color(0xFF141715),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 2),
                              Text(
                                'pro_title'.tr,
                                style: const TextStyle(
                                  fontSize: 31,
                                  height: 1.08,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  color: Color(0xFF121715),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'pro_subtitle'.tr,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF08C567),
                                ),
                              ),
                              const SizedBox(height: 14),
                              ...<String>[
                                'pro_benefit_accounts',
                                'pro_benefit_status',
                                'pro_benefit_files',
                                'pro_benefit_no_ads',
                              ].indexed.map(
                                (entry) => Padding(
                                  padding: EdgeInsets.only(
                                    bottom: entry.$1 == 3 ? 0 : 8,
                                  ),
                                  child: _BenefitRow(label: entry.$2.tr),
                                ),
                              ),
                              if (isWeekYear) ...[
                                const SizedBox(height: 20),
                                _PlanCard(
                                  key: const Key('pro-weekly-plan'),
                                  title: 'pro_weekly'.tr,
                                  price:
                                      '${week.displayPrice}/${'pro_week_short'.tr}',
                                  secondaryText: week.hasThreeDayTrial
                                      ? 'pro_trial_3_days'.tr
                                      : null,
                                  minHeight: 70,
                                  selected:
                                      selected == SubscriptionPeriod.weekly,
                                  enabled: !pending,
                                  onTap: () => controller.select(
                                    SubscriptionPeriod.weekly,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _PlanCard(
                                  key: const Key('pro-yearly-plan'),
                                  title: 'pro_yearly'.tr,
                                  price:
                                      '${year.displayPrice}/${'pro_year_short'.tr}',
                                  secondaryText:
                                      '${'pro_approx'.tr} ${subscriptions.yearlyWeeklyEquivalent}/${'pro_week_short'.tr}',
                                  badgeText:
                                      subscriptions.yearlySavingsPercent == null
                                      ? null
                                      : '${'pro_save'.tr} ${subscriptions.yearlySavingsPercent}%',
                                  minHeight: 76,
                                  selected:
                                      selected == SubscriptionPeriod.yearly,
                                  enabled: !pending,
                                  onTap: () => controller.select(
                                    SubscriptionPeriod.yearly,
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(height: 44),
                                _MonthlyOfferSummary(
                                  key: const Key('pro-monthly-summary'),
                                  hasThreeDayTrial: month.hasThreeDayTrial,
                                  price: month.displayPrice,
                                  comparePrice: subscriptions
                                      .monthlyCompareDisplayPrice,
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (showFeedback &&
                                  subscriptions.error.value.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  subscriptions.error.value.tr,
                                  key: const Key('pro-error'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFB42318),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              if (showFeedback &&
                                  subscriptions.notice.value.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  subscriptions.notice.value.tr,
                                  key: const Key('pro-notice'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF087A47),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 22),
                              AnimatedBuilder(
                                animation: _wiggleCtrl,
                                builder: (context, child) {
                                  if (loading || pending) return child!;
                                  final v = _wiggleCtrl.value;
                                  final pulse =
                                      0.5 - 0.5 * math.cos(v * 2 * math.pi);
                                  final scale = 1.0 + pulse * 0.05;
                                  double dx = 0;
                                  double angle = 0;
                                  if (v < 0.45) {
                                    final t = v / 0.45;
                                    final damper = 1.0 - t * 0.65;
                                    final wave = math.sin(t * 6 * math.pi);
                                    dx = wave * 6.5 * damper;
                                    angle = wave * 0.022 * damper;
                                  }
                                  final sheenOffset = -1.6 + v * 3.2;
                                  return Transform.translate(
                                    offset: Offset(dx, 0),
                                    child: Transform.rotate(
                                      angle: angle,
                                      child: Transform.scale(
                                        scale: scale,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF08C567)
                                                    .withValues(
                                                      alpha:
                                                          0.24 + pulse * 0.24,
                                                    ),
                                                blurRadius: 12 + pulse * 10,
                                                offset: const Offset(0, 5),
                                              ),
                                            ],
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            child: Stack(
                                              children: [
                                                child!,
                                                Positioned.fill(
                                                  child: IgnorePointer(
                                                    child:
                                                        FractionalTranslation(
                                                          translation: Offset(
                                                            sheenOffset,
                                                            0,
                                                          ),
                                                          child: Transform.rotate(
                                                            angle: 0.35,
                                                            child: Container(
                                                              width: 48,
                                                              decoration:
                                                                  const BoxDecoration(
                                                                    gradient: LinearGradient(
                                                                      colors: [
                                                                        Color(
                                                                          0x00FFFFFF,
                                                                        ),
                                                                        Color(
                                                                          0x66FFFFFF,
                                                                        ),
                                                                        Color(
                                                                          0x00FFFFFF,
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: FilledButton(
                                    key: const Key('pro-continue'),
                                    onPressed: !pending && !loading
                                        ? controller.purchase
                                        : null,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF08C567),
                                      disabledBackgroundColor: const Color(
                                        0xFFB7DEC9,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: loading || pending
                                        ? const SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            'pro_continue'.tr,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.3,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'pro_auto_renew'.tr,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF718078),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: _FooterLink(
                                      key: const Key('pro-privacy'),
                                      label: 'pro_privacy_policy'.tr,
                                      alignment: Alignment.centerLeft,
                                      onTap: () => _openExternal(
                                        subscriptions.config.privacyPolicyUrl,
                                        'pro_link_not_configured',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _FooterLink(
                                      key: const Key('pro-terms'),
                                      label: 'pro_terms'.tr,
                                      alignment: Alignment.centerRight,
                                      onTap: () => _openExternal(
                                        subscriptions.config.termsOfServiceUrl,
                                        'pro_link_not_configured',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Icon(Icons.circle, size: 6.5, color: Color(0xFF08C567)),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14.5,
            height: 1.28,
            fontWeight: FontWeight.w500,
            color: Color(0xFF1C1F1D),
          ),
        ),
      ),
    ],
  );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.title,
    required this.price,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.minHeight,
    this.secondaryText,
    this.badgeText,
  });

  final String title;
  final String price;
  final double minHeight;
  final String? secondaryText;
  final String? badgeText;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? const Color(0xFF08C567)
        : const Color(0xFFDCE5E0);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Material(
        color: selected ? const Color(0xFFEAFBF2) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: selected ? 2.0 : 1.2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? const Color(0xFF087A47)
                        : const Color(0xFF97AAA1),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            height: 1.18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF121715),
                          ),
                        ),
                        if (secondaryText != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            secondaryText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.18,
                              color: Color(0xFF68776F),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.44,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            price,
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 16.5,
                              height: 1.18,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? const Color(0xFF087A47)
                                  : const Color(0xFF121715),
                            ),
                          ),
                          if (badgeText != null) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD3F4E2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                badgeText!,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF087A47),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthlyOfferSummary extends StatelessWidget {
  const _MonthlyOfferSummary({
    super.key,
    required this.hasThreeDayTrial,
    required this.price,
    required this.comparePrice,
  });

  final bool hasThreeDayTrial;
  final String price;
  final String comparePrice;

  @override
  Widget build(BuildContext context) {
    final monthShort = 'pro_month_short'.tr;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasThreeDayTrial) ...[
          Text(
            'pro_month_trial_line'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: Color(0xFF1F2A24),
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text.rich(
          TextSpan(
            style: const TextStyle(
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C2320),
            ),
            children: [
              TextSpan(text: '${'pro_month_then'.tr} $price/$monthShort ('),
              TextSpan(
                text: '${'pro_month_was'.tr} $comparePrice/$monthShort',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3A34),
                  decoration: TextDecoration.lineThrough,
                  decorationThickness: 1.5,
                ),
              ),
              const TextSpan(text: ')'),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    super.key,
    required this.label,
    required this.onTap,
    required this.alignment,
  });

  final String label;
  final VoidCallback onTap;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Align(
        alignment: alignment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF095E3D),
            ),
          ),
        ),
      ),
    ),
  );
}
