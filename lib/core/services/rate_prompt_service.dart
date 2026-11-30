import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../ads/ad_service.dart';
import '../di/di.dart';
import '../models/app_preferences.dart';
import '../repositories/preferences_repository.dart';
import '../widgets/rate_app_dialog.dart';

class RatePromptService {
  RatePromptService(
    this._preferences, {
    DateTime Function()? clock,
    this.promptDelay = const Duration(milliseconds: 600),
  }) : _clock = clock ?? DateTime.now;

  static const Duration minWebSessionDuration = Duration(seconds: 15);
  static const int maxAutoPrompts = 3;

  final PreferencesRepository _preferences;
  final DateTime Function() _clock;
  final Duration promptDelay;

  bool _promptedThisSession = false;
  bool _isPresenting = false;
  DateTime? _webSessionStartedAt;
  bool _directChatLaunched = false;
  bool _pendingReturnAction = false;

  AppPreferences get _prefs => _preferences.value.value;

  @visibleForTesting
  bool get promptedThisSession => _promptedThisSession;

  @visibleForTesting
  void resetSessionState() {
    _promptedThisSession = false;
    _isPresenting = false;
    _webSessionStartedAt = null;
    _directChatLaunched = false;
    _pendingReturnAction = false;
  }

  /// Marks that the user just entered a WhatsApp Web session.
  void markWebSessionStarted({DateTime? now}) {
    _webSessionStartedAt = now ?? _clock();
  }

  /// Called when the user returns to Home from a Web session.
  /// Only counts as a positive action if they stayed at least [minWebSessionDuration].
  Future<bool> onReturnedFromWebSession(
    BuildContext context, {
    DateTime? now,
  }) async {
    final startedAt = _webSessionStartedAt;
    _webSessionStartedAt = null;
    if (startedAt == null) return false;
    final current = now ?? _clock();
    if (current.difference(startedAt) < minWebSessionDuration) {
      return false;
    }
    return recordPositiveAction(context: context, now: current);
  }

  /// Marks that the user successfully launched a Direct Chat into WhatsApp.
  void markDirectChatLaunched() {
    _directChatLaunched = true;
  }

  /// Called when the user resumes DirectChatPage after launching WhatsApp.
  Future<bool> onReturnedFromDirectChat(
    BuildContext context, {
    DateTime? now,
  }) async {
    if (!_directChatLaunched) return false;
    _directChatLaunched = false;
    return recordPositiveAction(context: context, now: now);
  }

  /// Marks that the user interacted with a data-bearing feature screen
  /// (e.g. Deleted Messages or Downloads) so returning to Home counts as a
  /// positive action.
  void markPendingReturnAction() {
    _pendingReturnAction = true;
  }

  /// Consumes any pending return action when landing back on HomePage.
  Future<bool> consumePendingReturnAction(
    BuildContext context, {
    DateTime? now,
  }) async {
    if (!_pendingReturnAction) return false;
    _pendingReturnAction = false;
    return recordPositiveAction(context: context, now: now);
  }

  /// Persists the user's chosen star rating (1..5).
  Future<void> saveRatedStars(int stars) async {
    final clamped = stars.clamp(1, 5);
    try {
      await _preferences.update({'ratedStars': clamped});
    } catch (_) {}
  }

  /// Records a completed positive user action and triggers the rate prompt
  /// if all eligibility and guard conditions are satisfied.
  Future<bool> recordPositiveAction({
    BuildContext? context,
    bool showIfEligible = true,
    DateTime? now,
  }) async {
    final prefs = _prefs;
    if (prefs.ratedStars > 0 || prefs.ratePromptCount >= maxAutoPrompts) {
      return false;
    }

    final nextActions = prefs.rateActionsSincePrompt + 1;
    try {
      await _preferences.update({'rateActionsSincePrompt': nextActions});
    } catch (_) {
      return false;
    }

    if (!showIfEligible || context == null || !context.mounted) {
      return false;
    }
    return maybeShowPrompt(context, now: now);
  }

  /// Evaluates whether the auto-prompt is allowed to display right now.
  bool shouldPromptNow({DateTime? now}) {
    final prefs = _prefs;
    if (prefs.ratedStars > 0) return false;
    if (_promptedThisSession) return false;
    if (prefs.ratePromptCount >= maxAutoPrompts) return false;

    if (services.isRegistered<AdService>()) {
      final adService = services<AdService>();
      if (adService.isShowingFullScreenAd.value || adService.inSplash.value) {
        return false;
      }
    }

    final requiredActions = _requiredActionsFor(prefs.ratePromptCount);
    if (prefs.rateActionsSincePrompt < requiredActions) {
      return false;
    }

    final cooldown = _cooldownFor(prefs.ratePromptCount);
    if (cooldown > Duration.zero && prefs.lastRatePromptAtMs > 0) {
      final current = now ?? _clock();
      final lastPrompt = DateTime.fromMillisecondsSinceEpoch(
        prefs.lastRatePromptAtMs,
      );
      if (current.difference(lastPrompt) < cooldown) {
        return false;
      }
    }

    return true;
  }

  /// Shows the rate dialog if eligible and no conflicting UI/ad is active.
  Future<bool> maybeShowPrompt(BuildContext context, {DateTime? now}) async {
    if (_isPresenting || !shouldPromptNow(now: now)) return false;
    _isPresenting = true;
    try {
      if (promptDelay > Duration.zero) {
        await Future<void>.delayed(promptDelay);
      }
      if (!context.mounted) return false;
      final current = now ?? _clock();
      if (!shouldPromptNow(now: current)) return false;
      if (Get.isDialogOpen == true || Get.isBottomSheetOpen == true) {
        return false;
      }

      _promptedThisSession = true;
      final nextCount = _prefs.ratePromptCount + 1;
      try {
        await _preferences.update({
          'ratePromptCount': nextCount,
          'lastRatePromptAtMs': current.millisecondsSinceEpoch,
          'rateActionsSincePrompt': 0,
        });
      } catch (_) {}

      if (!context.mounted) return false;
      await showRateAppDialog(
        context,
        initialStars: _prefs.ratedStars,
        onRated: saveRatedStars,
      );
      return true;
    } finally {
      _isPresenting = false;
    }
  }

  int _requiredActionsFor(int promptCount) {
    switch (promptCount) {
      case 0:
        return 1;
      case 1:
        return 2;
      case 2:
        return 3;
      default:
        return 999;
    }
  }

  Duration _cooldownFor(int promptCount) {
    switch (promptCount) {
      case 0:
        return Duration.zero;
      case 1:
        return const Duration(days: 3);
      case 2:
        return const Duration(days: 7);
      default:
        return const Duration(days: 3650);
    }
  }
}
