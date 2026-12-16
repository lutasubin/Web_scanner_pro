# Phân tích & Khắc phục triệt để vi phạm AdMob: Quảng cáo trên màn hình có nội dung trùng lặp

- **Ngày xử lý:** 16/12/2026
- **Ứng dụng:** WA Web Scanner - Dual App (`com.weappsinc.webscanerpro`)
- **Phiên bản bị gắn cờ:** `0.1.4` (`0.1.4+5`)
- **Lỗi AdMob Policy Center:** *"Quảng cáo do Google phân phát xuất hiện trên các màn hình có nội dung trùng lặp"* (*Google-served ads on screens with replicated content*)

---

## 1. Tại sao bị lỗi vi phạm này?

### 1.1. Chính sách Google AdMob / AdSense liên quan
Theo **Google Publisher Policies (Scraped / Replicated Content & Framing Third-Party Content)**, nhà phát triển **tuyệt đối không được đặt quảng cáo do Google phân phát** (Banner, Native, hoặc quảng cáo đè lên màn hình) trên các màn hình:
- Nhúng/khung lại (iframe / `WebView`) nội dung của trang web bên thứ ba (ở đây là `https://web.whatsapp.com/`).
- Sao chép hoặc hiển thị lại nội dung không phải do chính ứng dụng tạo ra mà không bổ sung giá trị nội dung gốc đáng kể trên màn hình đó.

### 1.2. Nguyên nhân gốc rễ trong mã nguồn bản `0.1.4`
Ảnh chụp màn hình từ AdMob Policy Center chỉ đích danh màn hình **`WebSessionActivity`** (đang tải `https://web.whatsapp.com/` ở màn hình quét QR "Scan to log in") có gắn **Adaptive / Collapsible Banner Ad** ở đáy màn hình.

Trong mã nguồn cũ (`0.1.4`), lỗi xuất phát từ 4 mắt xích:
1. **`WebSessionActivity.kt`**:
   - Khởi tạo `AdView` (`attachAdaptiveTestBanner`) và gắn trực tiếp vào đáy layout chứa `FixedWidthWebView` đang mở `web.whatsapp.com`.
   - Mặc định `bannerEnabled = true` và fallback `TEST_BANNER_AD_UNIT_ID` sang Ad Unit thật (`ca-app-pub-8885343988640187/1657166677`).
   - Sử dụng **Collapsible Banner** (`collapsible=bottom`) — khi mở rộng còn che phủ lên nội dung WebView, càng tăng rủi ro vi phạm chính sách.
2. **`WebBridge.kt`**: Truyền `banner_enabled`, `banner_collapsible`, `banner_ad_unit_id` qua `Intent` vào `WebSessionActivity`.
3. **`HomeController.dart` & `SessionsController.dart`**: Tính toán `bannerEnabled` từ `rc.bannerWebEnabled` (mặc định `true`) và gửi xuống native khi gọi `openSession`.
4. **`RemoteConfigService.dart` & `remoteconfig.template.json`**: Tham số `banner_web_enabled` mặc định là `true`.

---

## 2. Giải pháp khắc phục triệt để đã thực hiện

Không chỉ tắt cờ Remote Config (vì rủi ro bật lại nhầm hoặc reviewer test trước khi fetch Remote Config), toàn bộ khả năng hiển thị quảng cáo trong màn hình WebView đã bị **gỡ bỏ hoàn toàn ở tầng mã nguồn**:

| Thành phần | File thay đổi | Thay đổi cụ thể |
|---|---|---|
| Android WebView Activity | [`WebSessionActivity.kt`](../android/app/src/main/kotlin/com/weappsinc/webscanerpro/web/WebSessionActivity.kt) | Gỡ bỏ hoàn toàn `AdView`, `AdSize`, `AdRequest`, `AdMobAdapter`, `attachAdaptiveTestBanner()`, `TEST_BANNER_AD_UNIT_ID`, extras `banner_*` trong `onCreate`/`switchSession` và lifecycle `pause`/`resume`/`destroy`. |
| Android MethodChannel Bridge | [`WebBridge.kt`](../android/app/src/main/kotlin/com/weappsinc/webscanerpro/web/WebBridge.kt) | Chỉ truyền `id` và `is_pro` vào `WebSessionActivity`, xóa bỏ hoàn toàn các tham số `banner_*`. |
| Flutter Controllers | [`home_controller.dart`](../lib/features/home/home_controller.dart), [`sessions_controller.dart`](../lib/features/sessions/sessions_controller.dart) | Gỡ bỏ logic tính toán và truyền `bannerEnabled` / `bannerCollapsible` / `bannerAdUnitId` khi gọi `openSession`. Vẫn giữ `inter_web_into` (chạy trên màn hình gốc Flutter trước khi mở WebView) và `inter_web_back` (chạy trên màn hình gốc Flutter sau khi đóng WebView). |
| Remote Config (App) | [`remote_config_service.dart`](../lib/core/ads/remote_config_service.dart) | Khóa cứng `bannerWebEnabled = false` cả ở default lẫn sau khi `_syncFromRemoteConfig()` (kể cả server có gửi `true` thì app mới vẫn luôn bỏ qua). |
| Remote Config (Template) | [`remoteconfig.template.json`](../remoteconfig.template.json) | Đặt `"banner_web_enabled": "false"` kèm cảnh báo `[DEPRECATED - LUÔN ĐỂ FALSE]` để khi publish lên Firebase sẽ tắt ngay banner cho người dùng đang ở bản cũ `0.1.4`. |
| Debug UI | [`ads_debug_page.dart`](../lib/features/settings/ads_debug_page.dart) | Thay công tắc bật/tắt `banner_web_enabled` thành mục khóa `LOCKED OFF` có giải thích chính sách. |
| Unit Tests | [`ads_and_remote_config_test.dart`](../test/ads_and_remote_config_test.dart), [`home_controller_test.dart`](../test/home_controller_test.dart) | Thêm assertion đảm bảo `bannerWebEnabled == false` và `openSession` không bao giờ truyền tham số banner. |

---

## 3. Các bước cần làm ngay để gỡ cảnh báo AdMob (Checklist phát hành)

1. **Publish Firebase Remote Config ngay lập tức** (để tắt banner cho user đang dùng bản `0.1.4`):
   - Trên Firebase Console → **Remote Config** → đổi `banner_web_enabled` thành `false` và bấm **Publish changes** (hoặc deploy từ [`remoteconfig.template.json`](../remoteconfig.template.json)).
2. **Tăng version trong `pubspec.yaml`** (ví dụ từ `0.1.4+5` lên `0.1.5+6`), build lại AAB release (`flutter build appbundle --release`).
3. **Kiểm tra thủ công trên thiết bị thật trước khi upload**:
   - Mở **Dual App** (`WebSessionActivity`) ở cả trạng thái **chưa đăng nhập (QR / Phone code)** và **đã đăng nhập (Chat list & Chat detail)**.
   - Xác nhận **tuyệt đối không có Banner/Native/App Open Ad** nào xuất hiện trên màn hình `WebSessionActivity`.
   - Kiểm tra các màn hình gốc Flutter (`HomePage`, `SessionsPage`, `StatusesPage`, `HistoryPage`, `FilesPage`, `DirectChatPage`, `SettingsPage`) vẫn hiển thị quảng cáo bình thường và không che khuất nút bấm.
4. **Tải bản mới lên Google Play Console** và chờ bản cập nhật được duyệt (Live trên Production).
5. **Gửi yêu cầu xem xét (Request Review) trên AdMob Policy Center**:
   - Vào **Trung tâm chính sách (Policy Center)** → chọn sự cố → bấm **Yêu cầu xem xét** sau khi bản mới đã live trên Play Store.
   - Ghi chú ngắn gọn (nếu có ô mô tả): *"Removed all Google-served banner ads from the WebView screen (`WebSessionActivity`) that displays web.whatsapp.com. Ads are now strictly restricted to original native app screens."*

---

## 4. Quy tắc phòng tránh cho tương lai (AdMob Policy Guardrails)

### KHÔNG BAO GIỜ làm (Hard Rules)
1. **Không đặt bất kỳ định dạng quảng cáo nào (Banner, Collapsible Banner, Native, App Open) bên trong hoặc đè lên màn hình `WebView` tải trang web bên thứ ba** (`web.whatsapp.com`, trang trợ giúp ngoài, trang web bất kỳ).
2. **Không đặt quảng cáo trên màn hình trống, màn hình chỉ có vòng xoay loading, hoặc màn hình không có nội dung/chức năng gốc của ứng dụng** (*Ads on screens without publisher content*).
3. **Không đặt quảng cáo quá sát nút điều hướng / nút đóng / vùng nhập liệu** dễ gây bấm nhầm (*Accidental clicks*), đặc biệt là Collapsible Banner cần có khoảng đệm rõ ràng.
4. **Không bật lại `banner_web_enabled` trên Firebase Remote Config** (giữ nguyên `false` cho đến khi không còn user nào ở bản `0.1.4`).
5. **Không dùng Production Ad Unit ID làm fallback với tên biến `TEST_*`** (tránh nhầm lẫn giữa test và production khi phát triển).

### ĐƯỢC PHÉP làm (Safe Placements)
- **Banner / Native Ad** trên các màn hình UI gốc do app tự xây dựng: `HomePage`, `SessionsPage`, `StatusesPage`, `HistoryPage`, `FilesPage`, `DirectChatPage`, `SettingsPage`, `LanguagePage`, `OnboardingPage`, `ExitAppDialog`.
- **Interstitial Ad chuyển cảnh** (`inter_web_into` trước khi mở WebView, `inter_web_back` sau khi đóng WebView và đã quay về màn hình Flutter gốc), tuân thủ cooldown (`inter_interval_sec >= 30`) và không hiển thị đột ngột giữa thao tác người dùng.

### Checklist bắt buộc trước mỗi lần thêm vị trí quảng cáo mới (PR Review)
- [ ] Màn hình đặt quảng cáo có phải là UI gốc của ứng dụng (không phải `WebView` / nội dung bên thứ ba) không?
- [ ] Màn hình có nội dung/chức năng rõ ràng ngay cả khi dữ liệu người dùng chưa có (empty state có hướng dẫn hữu ích) không?
- [ ] Quảng cáo có tuân thủ `AdService.adsAllowed` (tắt hoàn toàn với user Pro và khi `ads_global_enabled = false`) không?
- [ ] Đã kiểm tra layout trên màn hình nhỏ (không tràn, không đè nút bấm, không che chữ)?
