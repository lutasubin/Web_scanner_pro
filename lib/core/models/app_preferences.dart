import 'package:flutter/material.dart';

class AppPreferences {
  const AppPreferences({
    this.theme = 'system',
    this.onboardingDone = false,
    this.languageCode = 'vi',
    this.showHomeHand = true,
    this.shownNotifyDialog = false,
    this.shownStorageDialog = false,
    this.captureEnabled = true,
    this.ratedStars = 0,
    this.ratePromptCount = 0,
    this.lastRatePromptAtMs = 0,
    this.rateActionsSincePrompt = 0,
  });

  factory AppPreferences.fromMap(Map<Object?, Object?> map) => AppPreferences(
    theme: map['theme'] as String? ?? 'system',
    onboardingDone: map['onboardingDone'] as bool? ?? false,
    languageCode: map['languageCode'] as String? ?? 'vi',
    showHomeHand: map['showHomeHand'] as bool? ?? true,
    shownNotifyDialog: map['shownNotifyDialog'] as bool? ?? false,
    shownStorageDialog: map['shownStorageDialog'] as bool? ?? false,
    captureEnabled: map['captureEnabled'] as bool? ?? true,
    ratedStars: ((map['ratedStars'] as num?)?.toInt() ?? 0).clamp(0, 5),
    ratePromptCount: ((map['ratePromptCount'] as num?)?.toInt() ?? 0)
        .clamp(0, 100),
    lastRatePromptAtMs: (map['lastRatePromptAtMs'] as num?)?.toInt() ?? 0,
    rateActionsSincePrompt:
        ((map['rateActionsSincePrompt'] as num?)?.toInt() ?? 0).clamp(0, 1000),
  );

  final String theme;
  final bool onboardingDone;
  final String languageCode;
  final bool showHomeHand;
  final bool shownNotifyDialog;
  final bool shownStorageDialog;
  final bool captureEnabled;
  final int ratedStars;
  final int ratePromptCount;
  final int lastRatePromptAtMs;
  final int rateActionsSincePrompt;

  ThemeMode get themeMode => switch (theme) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}
