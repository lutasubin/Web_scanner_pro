# Phân tích gốc rễ ANR & Crash (Play Console Vitals) và Quy tắc phòng tránh

Ngày lập: **02/12/2026** (dữ liệu Play Console 28 ngày: bản `0.1.1` & `0.1.2`, tổng 13 nhóm ANR + 1 nhóm Crash `SIGABRT`).

---

## 1. Phân loại & nguyên nhân gốc rễ

Toàn bộ 14 sự cố trên Play Console quy về **4 nguyên nhân gốc rễ cụ thể trong codebase**:

### Nhóm A — Google Mobile Ads SDK khởi tạo & load ad đồng bộ trên Main Thread (6/13 ANR)
- **Biểu hiện trên Play Console**:
  - `chromium-SystemWebViewGoogle6432.aab ... ProxyChangeListener.c` -> `com.google.android.gms.ads.internal.webview.ai.<init>`
  - `io.flutter.plugins.googlemobileads.FlutterMobileAdsWrapper$1.run`
  - `:com.google.android.gms.policy_ads_fdr_dynamite` (`m84.byc.e` — tranh chấp khóa; `m84.bus.a` — lệnh gọi Binder chậm)
  - `[libdexfile.so] art::DexFileVerifier::CheckIntraClassDataItemMethods`
- **Nguyên nhân**:
  - `android/app/src/main/AndroidManifest.xml` **thiếu 2 meta-data tối ưu bắt buộc của Google Mobile Ads SDK**:
    - `com.google.android.gms.ads.flag.OPTIMIZE_INITIALIZATION = true`
    - `com.google.android.gms.ads.flag.OPTIMIZE_AD_LOADING = true`
  - Khi thiếu 2 cờ này, `MobileAds.initialize()` và `loadAd()` thực hiện load Dynamite DEX, tạo WebView nội bộ, gọi `registerReceiver` Binder IPC và đọc `SharedPreferences` trực tiếp trên **Main Thread**. Trên máy cấu hình yếu (Redmi 15C, Itel A04, chip MediaTek), tác vụ này vượt quá 5 giây -> **ANR**.

### Nhóm B — Flutter Impeller `SurfaceCreated` deadlock & `SIGABRT` trên máy 32-bit `armeabi-v7a` (3 sự cố lớn nhất — 37.6% tổng lỗi)
- **Biểu hiện trên Play Console**:
  - `[split_config.armeabi_v7a.apk!libflutter.so] fml::KillProcess()` (`SIGABRT` — **18.8%**)
  - `[split_config.armeabi_v7a.apk] std::__fl::condition_variable::wait` -> `fml::ManualResetWaitableEvent::Wait()` -> `flutter::SurfaceCreated` (**12.5%**, máy Itel A04 / Itel A669W)
  - `[split_config.armeabi_v7a.apk] flutter::SurfaceCreated` (**6.3%**)
- **Nguyên nhân**:
  - Flutter bật **Impeller** mặc định trên Android, nhưng các máy 32-bit `armeabi-v7a` giá rẻ (GPU PowerVR / Mali cũ) gặp lỗi driver Vulkan/GLES khiến Raster Thread bị kẹt hoặc crash (`fml::KillProcess()`), làm Main Thread chờ vô hạn ở `SurfaceCreated` -> `ManualResetWaitableEvent::Wait()`.
  - Đồng thời ngay lúc `MainActivity` dựng Surface ở frame 0, `lib/main.dart` phóng đồng loạt Firebase + Remote Config + Billing + MobileAds cùng lúc trên Main Thread, làm trầm trọng thêm tình trạng nghẽn surface.

### Nhóm C — Ghi đĩa đồng bộ (`editor.commit()`) & Binder IPC trên Main Thread trong PlatformChannel (4/13 ANR)
- **Biểu hiện trên Play Console**:
  - `flutter::PlatformViewAndroidJNIImpl::FlutterViewHandlePlatformMessage` (2 nhóm: 6.3% + 6.3%)
  - `io.flutter.plugin.platform.PlatformPlugin.setSystemChromeApplicationSwitcherDescription` (Binder chậm)
  - `:com.google.android.gms.dynamite_measurementdynamite` (Binder chậm)
  - `com.mediatek.boostfwk.policy.touch.TouchPolicy.initThread`
- **Nguyên nhân trong code**:
  - `SettingsBridge.kt` (dòng 69) và `WebSessionStore.kt` (dòng 37, 82, 92) gọi **`SharedPreferences.Editor.commit()`** trực tiếp trên **Main Thread** (ép `fsync()` đồng bộ xuống eMMC). Trên máy giá rẻ có bộ nhớ chậm, mỗi lệnh `commit()` có thể treo Main Thread hàng giây.
  - `MainActivity.kt` xử lý `getCapabilities` (gọi Binder IPC `NotificationManager.isNotificationListenerAccessGranted` + `WebViewFeature.isFeatureSupported`) trực tiếp trên **Main Thread**.

### Nhóm D — `StatusMonitorService` khóa `@Synchronized` trên Main Thread và poll 1.5s liên tục ở nền
- **Biểu hiện trên Play Console**:
  - Báo cáo ghi nhận ANR xảy ra ở **trạng thái Nền (Background)** trên máy yếu.
- **Nguyên nhân trong code**:
  - `StatusMonitorService.ensureRunning()` và `stopWatching()` dùng `@Synchronized`, lại được gọi trực tiếp trên **Main Thread** trong `MainActivity.configureFlutterEngine()` và mỗi lần `onResume()`.
  - `executor.scheduleWithFixedDelay(..., 1500ms)` quét toàn bộ thư mục SAF/DocumentFile + WhatsApp Media mỗi **1.5 giây liên tục kể cả khi app đã xuống nền**, gây cạn CPU/IO/Binder và tranh chấp khóa khi user quay lại app.

---

## 2. Giải pháp xử lý dứt điểm (đã triển khai)

1. **`android/app/src/main/AndroidManifest.xml`**:
   - Bật `com.google.android.gms.ads.flag.OPTIMIZE_INITIALIZATION = true`.
   - Bật `com.google.android.gms.ads.flag.OPTIMIZE_AD_LOADING = true`.
   - Đặt `io.flutter.embedding.android.EnableImpeller = false` (dùng Skia ổn định trên Android, tránh deadlock `SurfaceCreated` & `SIGABRT` trên máy `armeabi-v7a`).
2. **Loại bỏ toàn bộ Disk IO đồng bộ & Binder IPC khỏi Main Thread**:
   - Đổi toàn bộ `editor.commit()` sang `editor.apply()` trong `SettingsBridge.kt` và `WebSessionStore.kt`.
   - Chạy `getCapabilities`, `getSettings`, `updateSettings` trên background executor trong `MainActivity.kt` / `SettingsBridge.kt`.
3. **Tối ưu vòng đời `StatusMonitorService.kt`**:
   - Bỏ `@Synchronized` khỏi Main Thread; đẩy toàn bộ khởi tạo/dừng watcher sang một `SingleThreadScheduledExecutor` nền duy nhất.
   - Tạm dừng polling khi `MainActivity.onPause()` (`StatusMonitorService.pausePolling()`), chỉ chạy lại khi `onResume()`.
   - Tăng chu kỳ poll dự phòng từ `1.5s` lên `5s` (vì đã có `FileObserver` bắt sự kiện tức thời).
4. **Dàn trải khởi tạo SDK sau frame đầu tiên (`lib/main.dart`)**:
   - Đợi `WidgetsBinding.instance.addPostFrameCallback` rồi mới chạy `_initFirebaseAndRemoteConfig()` và `_initPurchasesAndAds()`, giúp `SurfaceCreated` và frame đầu của Flutter hoàn tất nhanh nhất không bị tranh chấp Main Thread.

---

## 3. Quy tắc phòng tránh cho các phiên bản sau (Checklist bắt buộc)

- **KHÔNG BAO GIỜ** gọi `SharedPreferences.Editor.commit()` trên Main Thread — luôn dùng `apply()` hoặc chạy trên background thread.
- **KHÔNG BAO GIỜ** thực hiện Binder IPC hệ thống (`NotificationManager`, `ContentResolver`, `PackageManager`, `DocumentFile`) trực tiếp trong `MethodChannel` handler trên Main Thread — luôn đẩy sang worker executor rồi trả `result.success(...)` về `mainHandler`.
- **KHÔNG BAO GIỜ** đặt `@Synchronized` trên hàm có thể bị gọi từ `Activity.onResume()` / `onCreate()` nếu khóa đó cũng được giữ bởi background thread.
- **KHÔNG BAO GIỜ** để polling timer chạy nền vô hạn khi app đang `onPause()`; luôn gắn vòng đời Activity/Process để tạm dừng khi app ở nền.
- **LUÔN GIỮ** 2 cờ `OPTIMIZE_INITIALIZATION=true` và `OPTIMIZE_AD_LOADING=true` trong `AndroidManifest.xml` khi tích hợp Google Mobile Ads SDK.
- **LUÔN DÀN TRẢI** việc khởi tạo các SDK nặng (Firebase, Remote Config, Billing, AdMob) sau frame đầu tiên (`addPostFrameCallback`) thay vì chạy đồng loạt trước khi Surface kịp dựng xong.
- Trước khi bật lại `EnableImpeller=true` ở các bản Flutter tương lai, bắt buộc test hồi quy trên máy 32-bit `armeabi-v7a` Android 12–14 (Itel/MediaTek/PowerVR) để đảm bảo không tái phát `SurfaceCreated` ANR và `fml::KillProcess()`.

---

## 4. Lỗi nháy màn hình (1-frame flash) khi mở trang hoặc chuyển tab

### Nguyên nhân gốc rễ
1. **`PlatformViewsService.initExpensiveAndroidView` (Hybrid Composition) trong `AppBannerAd`**:
   - Khi chạy với Skia (`EnableImpeller=false`), mỗi lần `initExpensiveAndroidView` được mount hoặc unmount, Flutter Engine phải chuyển đổi surface render của toàn bộ Activity giữa `FlutterSurfaceView` và `FlutterImageView`, gây **nháy 1 frame toàn màn hình** mỗi khi mở/đóng trang có banner.
2. **Đổi `placement` của `AppBannerAd` theo tab / bộ đếm reload**:
   - `FilesPage` truyền `placement: 'media_list_tab_$tabIdx'` và `StatusesPage` truyền `placement: 'status_page_tab_${activeTab}_$_bannerReloadCount'`.
   - Mỗi lần chuyển tab (`Images` <-> `Videos` <-> `Documents`, `Status` <-> `Saved`), `ValueKey` của `PlatformViewLink` đổi -> hủy toàn bộ Android `PlatformView` + `AdView` cũ và tạo mới -> vừa gây **nháy màn hình + nháy banner**, vừa gửi request AdMob dư thừa (giảm Show Rate).

### Giải pháp đã áp dụng
- Đổi `AppBannerAd` từ `initExpensiveAndroidView` sang **`PlatformViewsService.initSurfaceAndroidView`** (Texture Layer Hybrid Composition — render vào `SurfaceTexture`, không bao giờ đổi surface của `FlutterView`).
- Giữ `placement` cố định theo màn hình (`media_list`, `status_page`, `chat_list`) thay vì đổi theo tab hoặc reload counter.

### Quy tắc phòng tránh
- **KHÔNG** dùng `initExpensiveAndroidView` cho Banner/Native Ads nếu không thực sự bắt buộc — luôn ưu tiên `initSurfaceAndroidView` (TLHC) để tránh nháy màn hình khi điều hướng.
- **KHÔNG** gắn biến tab (`$tabIdx`, `activeTab`) vào `placement` hoặc `ValueKey` của `AppBannerAd`, để banner giữ nguyên trạng thái mượt mà khi chuyển tab và tránh spam request AdMob.

