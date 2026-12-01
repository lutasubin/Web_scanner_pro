import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:web_scanner_pro/core/ads/ad_service.dart';
import 'package:web_scanner_pro/core/ads/remote_config_service.dart';
import 'package:web_scanner_pro/core/localization/app_translations.dart';
import 'package:web_scanner_pro/core/purchases/pro_access_service.dart';
import 'package:web_scanner_pro/core/purchases/subscription_plan.dart';
import 'package:web_scanner_pro/core/purchases/subscription_service.dart';
import 'package:web_scanner_pro/features/pro/pro_controller.dart';
import 'package:web_scanner_pro/features/pro/pro_page.dart';

import 'helpers/fake_billing_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBillingGateway gateway;
  late SubscriptionService subscriptions;
  late ProAccessService access;

  setUp(() {
    Get.testMode = true;
    gateway = FakeBillingGateway();
    subscriptions = SubscriptionService(gateway);
    final remoteConfig = RemoteConfigService();
    final ads = AdService(remoteConfig, subscriptions: subscriptions);
    access = ProAccessService(subscriptions, ads, remoteConfig);
    Get.put(ProController(subscriptions, access, source: ProSource.home));
  });

  tearDown(() async {
    subscriptions.dispose();
    await gateway.dispose();
    Get.reset();
  });

  Widget buildPage({TextScaler scaler = TextScaler.noScaling}) =>
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child!,
        ),
        home: const ProPage(),
      );

  testWidgets('renders reference fallback plans with an active checkout', (
    tester,
  ) async {
    await subscriptions.initialize();
    await tester.pumpWidget(buildPage());

    expect(find.byKey(const Key('pro-artwork')), findsOneWidget);
    expect(find.text('Web Scanner Pro'), findsOneWidget);
    expect(find.text('Tài khoản WA kép trên một thiết bị'), findsOneWidget);
    expect(find.text('Truy cập tài khoản WA thứ hai'), findsOneWidget);
    expect(find.text('Lưu ảnh và video trạng thái'), findsOneWidget);
    expect(find.text('Quản lý tệp đã tải xuống'), findsOneWidget);
    expect(find.text('Sử dụng không quảng cáo'), findsOneWidget);
    expect(find.text(r'US$5/tuần'), findsOneWidget);
    expect(find.text(r'US$20/năm'), findsOneWidget);
    expect(find.text('Dùng thử miễn phí 3 ngày'), findsOneWidget);
    expect(find.text('Tiết kiệm 92%'), findsOneWidget);
    expect(find.byKey(const Key('pro-error')), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pro-continue')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('fits the full paywall including footer on a standard phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await subscriptions.initialize();
    await tester.pumpWidget(buildPage());

    final weekly = find.byKey(const Key('pro-weekly-plan'));
    final yearly = find.byKey(const Key('pro-yearly-plan'));
    final cta = find.byKey(const Key('pro-continue'));
    final privacy = find.byKey(const Key('pro-privacy'));
    final terms = find.byKey(const Key('pro-terms'));

    expect(tester.getTopLeft(weekly).dx, moreOrLessEquals(24, epsilon: 0.1));
    expect(tester.getTopLeft(yearly).dy - tester.getBottomLeft(weekly).dy, 12);
    expect(tester.getTopLeft(cta).dy - tester.getBottomLeft(yearly).dy, 22);
    expect(tester.getBottomLeft(privacy).dy, lessThanOrEqualTo(915));
    expect(tester.getBottomRight(terms).dy, lessThanOrEqualTo(915));
    expect(tester.takeException(), isNull);
  });

  testWidgets('selects the weekly plan', (tester) async {
    await tester.pumpWidget(buildPage());

    await tester.scrollUntilVisible(
      find.byKey(const Key('pro-weekly-plan')),
      300,
    );
    await tester.tap(find.byKey(const Key('pro-weekly-plan')));
    await tester.pump();

    expect(
      Get.find<ProController>().selectedPeriod.value,
      SubscriptionPeriod.weekly,
    );
  });

  testWidgets('is scrollable and overflow-free on a narrow large-text screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildPage(scaler: const TextScaler.linear(1.35)));
    await tester.scrollUntilVisible(find.byKey(const Key('pro-terms')), 400);

    expect(find.byKey(const Key('pro-terms')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens a void GetX paywall route without a bool route cast', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('vi'),
        fallbackLocale: const Locale('en'),
        home: const Scaffold(body: Text('Home')),
        getPages: [GetPage<void>(name: '/pro', page: ProPage.new)],
      ),
    );

    final result = access.openPaywall(ProSource.home);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pro-artwork')), findsOneWidget);

    Get.back<void>();
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(tester.takeException(), isNull);
  });
}
