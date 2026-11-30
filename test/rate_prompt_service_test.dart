import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:web_scanner_pro/core/ads/ad_service.dart';
import 'package:web_scanner_pro/core/di/di.dart';
import 'package:web_scanner_pro/core/localization/app_translations.dart';
import 'package:web_scanner_pro/core/platform/app_platform.dart';
import 'package:web_scanner_pro/core/repositories/preferences_repository.dart';
import 'package:web_scanner_pro/core/services/rate_prompt_service.dart';
import 'package:web_scanner_pro/core/theme/app_theme.dart';

void main() {
  const channel = MethodChannel('web_scanner_pro/test_rate_prompt_service');
  late Map<String, Object?> savedSettings;
  late List<String> openedUrls;
  late DateTime fakeNow;
  late RatePromptService service;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Get.testMode = true;
    openedUrls = <String>[];
    fakeNow = DateTime(2026, 11, 30, 10, 0);
    savedSettings = <String, Object?>{
      'theme': 'system',
      'onboardingDone': true,
      'languageCode': 'vi',
      'showHomeHand': false,
      'shownNotifyDialog': false,
      'shownStorageDialog': false,
      'captureEnabled': true,
      'ratedStars': 0,
      'ratePromptCount': 0,
      'lastRatePromptAtMs': 0,
      'rateActionsSincePrompt': 0,
    };

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'getSettings':
              return Map<String, Object?>.from(savedSettings);
            case 'updateSettings':
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              args.forEach((key, value) {
                savedSettings[key.toString()] = value;
              });
              return null;
            case 'openExternalUrl':
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              openedUrls.add(args['url']?.toString() ?? '');
              return null;
            default:
              return null;
          }
        });

    await configureDependencies(platform: AppPlatform(channel: channel));
    services<AdService>().inSplash.value = false;
    service = RatePromptService(
      services<PreferencesRepository>(),
      clock: () => fakeNow,
      promptDelay: Duration.zero,
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await services.reset();
    Get.reset();
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return captured;
  }

  testWidgets('First positive action shows dialog; rating stops future prompts', (
    tester,
  ) async {
    final context = await pumpHost(tester);

    final shownFuture = service.recordPositiveAction(context: context);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rate-star-4')), findsOneWidget);
    await tester.tap(find.byKey(const Key('rate-star-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-dialog-submit')));
    await tester.pumpAndSettle();

    expect(await shownFuture, isTrue);
    expect(savedSettings['ratedStars'], 4);
    expect(savedSettings['ratePromptCount'], 1);
    expect(openedUrls, ['market://details?id=com.weappsinc.webscanerpro']);

    // Even in a brand-new session 30 days later, auto-prompt must never show again.
    service.resetSessionState();
    fakeNow = fakeNow.add(const Duration(days: 30));
    final shownAgain = await service.recordPositiveAction(context: context);
    expect(shownAgain, isFalse);
  });

  testWidgets('Web session shorter than 15s is ignored; >= 15s triggers prompt', (
    tester,
  ) async {
    final context = await pumpHost(tester);

    service.markWebSessionStarted(now: fakeNow);
    fakeNow = fakeNow.add(const Duration(seconds: 10));
    final shortResult = await service.onReturnedFromWebSession(
      context,
      now: fakeNow,
    );
    expect(shortResult, isFalse);
    expect(savedSettings['rateActionsSincePrompt'], 0);

    service.markWebSessionStarted(now: fakeNow);
    fakeNow = fakeNow.add(const Duration(seconds: 15));
    final longFuture = service.onReturnedFromWebSession(context, now: fakeNow);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rate-dialog-later')), findsOneWidget);
    await tester.tap(find.byKey(const Key('rate-dialog-later')));
    await tester.pumpAndSettle();
    expect(await longFuture, isTrue);
  });

  testWidgets('Re-prompt follows 3-day/+2 actions, 7-day/+3 actions, then stops', (
    tester,
  ) async {
    final context = await pumpHost(tester);

    // Prompt #1 after 1 action -> user taps Later.
    final p1 = service.recordPositiveAction(context: context);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-dialog-later')));
    await tester.pumpAndSettle();
    expect(await p1, isTrue);
    expect(savedSettings['ratePromptCount'], 1);

    // Same session -> never re-prompts.
    expect(await service.recordPositiveAction(context: context), isFalse);

    // Next session, only 2 days later (< 3 days) -> blocked even with 2 actions.
    service.resetSessionState();
    fakeNow = fakeNow.add(const Duration(days: 2));
    expect(await service.recordPositiveAction(context: context), isFalse);
    expect(savedSettings['rateActionsSincePrompt'], 2);

    // Day 3 (total >= 3 days) with >= 2 actions -> Prompt #2 shows!
    fakeNow = fakeNow.add(const Duration(days: 1));
    final p2 = service.maybeShowPrompt(context);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rate-dialog-later')), findsOneWidget);
    await tester.tap(find.byKey(const Key('rate-dialog-later')));
    await tester.pumpAndSettle();
    expect(await p2, isTrue);
    expect(savedSettings['ratePromptCount'], 2);
    expect(savedSettings['rateActionsSincePrompt'], 0);

    // Next session, 7 days later: needs 3 actions before Prompt #3.
    service.resetSessionState();
    fakeNow = fakeNow.add(const Duration(days: 7));
    expect(await service.recordPositiveAction(context: context), isFalse); // 1
    expect(await service.recordPositiveAction(context: context), isFalse); // 2

    final p3 = service.recordPositiveAction(context: context); // 3 -> Prompt #3!
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rate-dialog-later')), findsOneWidget);
    await tester.tap(find.byKey(const Key('rate-dialog-later')));
    await tester.pumpAndSettle();
    expect(await p3, isTrue);
    expect(savedSettings['ratePromptCount'], 3);

    // After 3 prompts -> stops permanently.
    service.resetSessionState();
    fakeNow = fakeNow.add(const Duration(days: 30));
    expect(await service.recordPositiveAction(context: context), isFalse);
  });

  testWidgets('Does not overlap full-screen ads and preserves action count', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    services<AdService>().isShowingFullScreenAd.value = true;

    final shownDuringAd = await service.recordPositiveAction(context: context);
    expect(shownDuringAd, isFalse);
    expect(savedSettings['rateActionsSincePrompt'], 1);

    // Once ad closes, the preserved action makes the user eligible.
    services<AdService>().isShowingFullScreenAd.value = false;
    expect(service.shouldPromptNow(), isTrue);
  });
}
