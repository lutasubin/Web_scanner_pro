import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../ads/ad_service.dart';
import '../di/di.dart';
import '../platform/app_platform.dart';

const kPlayStoreMarketUrl = 'market://details?id=com.weappsinc.webscanerpro';
const kPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=com.weappsinc.webscanerpro';

/// Opens the app listing directly in Google Play (`market://`), falling back to
/// the HTTPS Play Store URL and finally copying the URL to clipboard.
Future<void> openPlayStore(BuildContext context) async {
  if (services.isRegistered<AdService>()) {
    services<AdService>().suppressNextHotOpen();
  }
  final platform = services.isRegistered<AppPlatform>()
      ? services<AppPlatform>()
      : AppPlatform();
  try {
    await platform.invoke<void>(
      'openExternalUrl',
      const {'url': kPlayStoreMarketUrl},
    );
    return;
  } catch (_) {
    // Fallback to HTTPS Play Store URL if Play Store app is unavailable.
  }
  try {
    await platform.invoke<void>(
      'openExternalUrl',
      const {'url': kPlayStoreUrl},
    );
  } catch (_) {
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

/// Shows [RateAppDialog], invokes [onRated] when the user submits a rating,
/// and redirects to Google Play when the chosen rating is 3 stars or higher.
Future<int?> showRateAppDialog(
  BuildContext context, {
  int initialStars = 0,
  Future<void> Function(int stars)? onRated,
}) async {
  final stars = await showDialog<int>(
    context: context,
    builder: (_) => RateAppDialog(initialStars: initialStars),
  );
  if (stars == null) return null;
  if (onRated != null) {
    await onRated(stars);
  }
  if (!context.mounted) return stars;
  if (stars >= 3) {
    await openPlayStore(context);
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('rate_thanks_feedback'.tr),
        duration: const Duration(seconds: 2),
      ),
    );
  }
  return stars;
}

class RateAppDialog extends StatefulWidget {
  const RateAppDialog({super.key, this.initialStars = 0});

  final int initialStars;

  @override
  State<RateAppDialog> createState() => _RateAppDialogState();
}

class _RateAppDialogState extends State<RateAppDialog> {
  late int _selectedStars = widget.initialStars.clamp(0, 5);

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFE7FAF0),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.star_rounded,
                size: 30,
                color: Color(0xFF08C567),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'rate_app'.tr,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1C1F1D),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'rate_dialog_subtitle'.tr,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFF5F6B64),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final star = index + 1;
                final isSelected = star <= _selectedStars;
                return IconButton(
                  key: Key('rate-star-$star'),
                  onPressed: () => setState(() => _selectedStars = star),
                  splashRadius: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: AnimatedScale(
                    scale: isSelected ? 1.1 : 1.0,
                    duration: const Duration(milliseconds: 140),
                    child: Icon(
                      isSelected
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 36,
                      color: isSelected
                          ? const Color(0xFFF5A623)
                          : const Color(0xFFC5CEC8),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const Key('rate-dialog-later'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      foregroundColor: const Color(0xFF5F6B64),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'rate_later'.tr,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const Key('rate-dialog-submit'),
                    onPressed: _selectedStars > 0
                        ? () => Navigator.of(context).pop(_selectedStars)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      backgroundColor: const Color(0xFF08C567),
                      disabledBackgroundColor: const Color(0xFFD9E3DD),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: const Color(0xFF8C9690),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'rate_submit'.tr,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
