import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:web_scanner_pro/core/di/di.dart';
import 'package:web_scanner_pro/core/localization/app_translations.dart';
import 'package:web_scanner_pro/core/platform/app_platform.dart';
import 'package:web_scanner_pro/core/theme/app_theme.dart';
import 'package:web_scanner_pro/features/settings/settings_page.dart';

void main() {
  const channel = MethodChannel('web_scanner_pro/test_settings_rate');
  late List<String> openedUrls;
  late bool failMarketUrl;
  late Map<String, Object?> savedSettings;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Get.testMode = true;
    openedUrls = <String>[];
    failMarketUrl = false;
    savedSettings = <String, Object?>{
      'theme': 'system',
      'onboardingDone': true,
      'languageCode': 'vi',
      'showHomeHand': false,
      'shownNotifyDialog': false,
      'shownStorageDialog': false,
      'captureEnabled': true,
      'ratedStars': 0,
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
              final url = args['url']?.toString() ?? '';
              openedUrls.add(url);
              if (failMarketUrl && url.startsWith('market://')) {
                throw PlatformException(code: 'open_url_failed');
              }
              return null;
            default:
              return null;
          }
        });

    await configureDependencies(platform: AppPlatform(channel: channel));
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await services.reset();
    Get.reset();
  });

  testWidgets('Selecting fewer than 3 stars saves rating, shows badge, and does not open Play Store', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        home: const SettingsPage(),
      ),
    );

    expect(find.byKey(const Key('settings-rate')), findsOneWidget);
    expect(find.byKey(const Key('settings-rate-badge')), findsNothing);

    await tester.tap(find.byKey(const Key('settings-rate')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rate-star-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-dialog-submit')));
    await tester.pumpAndSettle();

    expect(openedUrls, isEmpty);
    expect(savedSettings['ratedStars'], 2);
    expect(find.byKey(const Key('settings-rate-badge')), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Cảm ơn bạn đã gửi đánh giá!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reopening Rate App dialog pre-fills previously saved stars', (
    tester,
  ) async {
    savedSettings['ratedStars'] = 4;
    await configureDependencies(platform: AppPlatform(channel: channel));

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        home: const SettingsPage(),
      ),
    );

    expect(find.byKey(const Key('settings-rate-badge')), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-rate')));
    await tester.pumpAndSettle();

    final star4Icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('rate-star-4')),
        matching: find.byType(Icon),
      ),
    );
    final star5Icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('rate-star-5')),
        matching: find.byType(Icon),
      ),
    );
    expect(star4Icon.icon, Icons.star_rounded);
    expect(star5Icon.icon, Icons.star_outline_rounded);

    // Submit button is already enabled because 4 stars were pre-filled.
    await tester.tap(find.byKey(const Key('rate-dialog-submit')));
    await tester.pumpAndSettle();

    expect(openedUrls, [
      'market://details?id=com.weappsinc.webscanerpro',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Selecting 3 stars opens Google Play market link directly', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        home: const SettingsPage(),
      ),
    );

    await tester.tap(find.byKey(const Key('settings-rate')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rate-star-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-dialog-submit')));
    await tester.pumpAndSettle();

    expect(savedSettings['ratedStars'], 3);
    expect(openedUrls, [
      'market://details?id=com.weappsinc.webscanerpro',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Selecting 5 stars falls back to HTTPS Play Store URL when market fails', (
    tester,
  ) async {
    failMarketUrl = true;

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: const Locale('en'),
        fallbackLocale: const Locale('en'),
        home: const SettingsPage(),
      ),
    );

    await tester.tap(find.byKey(const Key('settings-rate')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rate-star-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-dialog-submit')));
    await tester.pumpAndSettle();

    expect(savedSettings['ratedStars'], 5);
    expect(openedUrls, [
      'market://details?id=com.weappsinc.webscanerpro',
      'https://play.google.com/store/apps/details?id=com.weappsinc.webscanerpro',
    ]);
    expect(tester.takeException(), isNull);
  });
}
