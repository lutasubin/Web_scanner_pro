# Kế hoạch UI/UX và subscription Web Scanner Pro

Ngày lập: **01/12/2026**. Trạng thái: **đã triển khai code; chờ product ID và cấu hình Play Console để nghiệm thu purchase thật**.

## 1. Mục tiêu và quyết định đã chốt

Xây màn nâng cấp Pro theo ảnh tham chiếu, dùng `assets/images/pro_image.png` làm artwork chính. Subscription dùng trực tiếp Google Play Billing thông qua package `in_app_purchase` đã có trong dự án; không lưu entitlement trên Supabase và không thêm backend riêng.

Quy tắc sản phẩm được hiểu như sau:

| Tính năng / hành động | Free | Pro |
|---|---|---|
| Tài khoản Web thứ 1 và thứ 2 | Dùng được, có ads | Dùng được, không ads |
| Tạo/mở tài khoản thứ 3 trở đi | Hiện paywall | Dùng được nếu thiết bị hỗ trợ multi-profile |
| Deleted Messages | Nhấn vào hiện paywall | Mở đầy đủ |
| Status Saver | Nhấn vào hiện paywall | Mở, xem và lưu trạng thái |
| Downloads / lưu ảnh-video thông thường | Dùng miễn phí, có ads | Dùng được, không ads |
| Direct Chat | Dùng miễn phí, có ads | Dùng được, không ads |
| Banner, native, interstitial, app-open và ads trong Web session | Có thể hiện theo Remote Config | Tắt toàn bộ |

Quy tắc ảnh tham chiếu chỉ dùng cho bố cục và phong cách. Dòng “tài khoản WA thứ hai” trong ảnh không được dùng để giới hạn Free còn một tài khoản; yêu cầu nghiệp vụ mới hơn là chỉ khóa từ tài khoản thứ ba.

## 2. UI/UX paywall

### 2.1. Bố cục

Tạo màn toàn trang, nền trắng, nằm trong `SafeArea`, hỗ trợ cuộn trên máy thấp và giới hạn chiều rộng trên tablet:

1. Nút đóng `X` ở góc trên trái, vùng chạm tối thiểu 48 dp.
2. Artwork `assets/images/pro_image.png` giữ đúng tỉ lệ `792:512`, không crop QR/điện thoại.
3. Tiêu đề **Web Scanner Pro**.
4. Subtitle màu xanh: **Mở khóa toàn bộ tính năng**.
5. Danh sách quyền lợi:
   - Thêm và sử dụng từ tài khoản WA thứ ba.
   - Xem tin nhắn đã xóa.
   - Lưu ảnh và video trạng thái.
   - Sử dụng không quảng cáo.
6. Hai thẻ gói: **Gói tuần** và **Gói năm**; gói năm được chọn mặc định.
7. Nút chính **TIẾP TỤC** cố định theo chiều rộng nội dung, nhưng vẫn nằm trong vùng cuộn để không che màn hình nhỏ.
8. Dòng tự động gia hạn/hủy bất cứ lúc nào, **Khôi phục giao dịch**, **Chính sách quyền riêng tư** và **Điều khoản dịch vụ**.

### 2.2. Trạng thái giá và trial

- Giá thật luôn ưu tiên `ProductDetails.price` do Google Play trả về để đúng tiền tệ/locale của người dùng.
- Giá local chỉ là fallback cho preview hoặc khi Play chưa trả dữ liệu:
  - Tuần: **US$5/tuần**.
  - Năm: **US$20/năm**.
- Giá tương đương theo tuần và phần trăm tiết kiệm của gói năm được tính từ `rawPrice`; không hard-code “88%”. Với fallback `$5` và `$20`, mức tiết kiệm hiển thị xấp xỉ **92%**.
- Dòng “Dùng thử miễn phí 3 ngày” chỉ hiện khi offer Google Play trả về thực sự có pricing phase miễn phí `P3D`. Người không đủ điều kiện trial sẽ không nhìn thấy lời hứa trial sai.
- Khi product ID còn trống hoặc store không khả dụng, màn vẫn render để kiểm tra UI nhưng nút mua bị vô hiệu hóa và hiện trạng thái **Chưa cấu hình Google Play** / **Không thể kết nối Google Play**.
- Khi mua đang pending, khóa đổi gói và đổi CTA thành **ĐANG XỬ LÝ…** để tránh tạo nhiều billing flow.

### 2.3. Hành vi đóng paywall

- Free mở paywall từ Deleted Messages, Status Saver hoặc tài khoản thứ ba rồi nhấn `X`: đóng paywall trước, sau đó yêu cầu hiện interstitial với trigger riêng theo nguồn.
- Nếu interstitial chưa preload, bị Remote Config tắt hoặc Google Ads lỗi, người dùng vẫn quay lại ngay; không chặn app chờ quảng cáo.
- Pro không bao giờ thấy interstitial khi đóng màn Pro.
- Mở paywall chủ động từ Home/Settings rồi đóng cũng dùng cùng cơ chế nếu vẫn là Free.

## 3. Google Play Console cần cấu hình sau

App sẽ để trống hai ID để chủ dự án điền sau:

```text
weeklyProductId = ''
yearlyProductId = ''
```

Đề xuất tạo hai subscription product tách biệt để mapping UI đơn giản và ít nhầm offer:

| Product | Base plan | Billing period | Giá local dự kiến | Offer |
|---|---|---|---|---|
| Weekly Pro | Auto-renewing | 1 tuần | USD 5 | Trial miễn phí 3 ngày |
| Yearly Pro | Auto-renewing | 1 năm | USD 20 | Trial miễn phí 3 ngày |

Trial không được tạo bằng code Flutter. Trial/base plan/offer và eligibility phải cấu hình trong Google Play Console; app đọc pricing phases và `offerToken` đủ điều kiện do Google trả về. Sau khi tạo sản phẩm, cần phát hành ít nhất lên Internal testing và thêm license tester để test billing thật.

## 4. Kiến trúc dự kiến

### 4.1. Thành phần mới

| Thành phần | Trách nhiệm |
|---|---|
| `SubscriptionConfig` | Giữ product ID trống, fallback price, legal URLs và khóa cấu hình |
| `BillingGateway` | Bọc `InAppPurchase.instance` để có thể mock trong test |
| `SubscriptionService` | Lắng nghe `purchaseStream`, query product, chọn offer, mua, restore và phát `isPro` |
| `SubscriptionPlan` | Model gói tuần/năm, giá store, trial eligibility, pricing phases và selected state |
| `ProAccessService` | Một điểm duy nhất quyết định gate tính năng và mở paywall theo `source` |
| `ProPage` / `ProController` | Render UI, chọn plan, gọi purchase/restore, trả kết quả khi đóng |

Trạng thái entitlement tối thiểu:

```text
unknown -> free | pro
free -> pendingPurchase -> free | pro
pro -> free (khi store không còn trả subscription active)
```

`SubscriptionService` phải đăng ký listener ngay khi app khởi động, trước khi người dùng có thể mua. Luồng purchased/restored hợp lệ sẽ bật Pro và gọi `completePurchase` khi `pendingCompletePurchase == true`.

### 4.2. Nguồn sự thật entitlement

- Không dùng Supabase, Firebase hoặc API riêng để lưu/check Pro.
- Google Play Billing qua `in_app_purchase` là nguồn entitlement; app refresh khi khởi động, khi quay lại foreground và khi người dùng chọn **Khôi phục giao dịch**.
- Không dùng một boolean local vĩnh viễn làm bằng chứng Pro.
- Subscription đã hủy nhưng còn thời hạn vẫn là Pro nếu Google Play còn trả purchase active; hết hạn/on-hold thì khóa lại sau lần refresh.
- Pending/cancel/error không mở Pro.

Giới hạn được chấp nhận của phương án không backend: client-side entitlement kém chống can thiệp hơn server verification và không có Real-time Developer Notifications. Đây là lựa chọn có chủ đích theo yêu cầu hiện tại; không đưa Supabase trở lại trong lần triển khai này.

### 4.3. Khởi động và ads

Thứ tự khởi động cần đổi để tránh một người đã mua Pro vẫn bị preload/show ads:

```text
register dependencies
  -> start purchase listener
  -> restore/refresh entitlement
  -> nếu Free: init/preload ads
  -> nếu Pro: không init hoặc dispose toàn bộ ad cache
```

`AdService` nhận trạng thái `isPro` và tự chặn ở lớp thấp nhất. Mỗi entry-point quảng cáo vẫn phải kiểm tra để widget quảng cáo biến mất ngay khi mua thành công:

- app-open/cold start/hot start;
- interstitial khi vào/ra Web, feature và paywall;
- banner Flutter;
- native ad Flutter/Android PlatformView;
- banner trong `WebSessionActivity` qua `bannerEnabled: false`;
- ads ở onboarding, language, home, accounts, files, direct chat, settings, history, status và exit dialog.

Khi Free nâng cấp thành công ngay trong phiên, dispose app-open/interstitial/native cache, hủy timer preload và rebuild banner/native về `SizedBox.shrink()` mà không cần restart app.

## 5. Gate theo từng luồng

### 5.1. Deleted Messages

- `HomePage.onDeletedMessages`: nếu Free gọi `ProAccessService.openPaywall(source: deletedMessages)`; không chạy interstitial “into” cũ và không mở route history.
- Nếu Pro mở `AppRoutes.history` trực tiếp và không show ads.
- Thêm guard ở route/controller để deep link hoặc native pending route không bypass paywall.

### 5.2. Status Saver

- `HomePage.onStatusSaver`: Free mở paywall; Pro mở `AppRoutes.statuses`.
- Guard lại các action `save` và `saveSelected` để không bypass bằng route/deep link hoặc viewer đang mở.
- Downloads/Files và thao tác mở, chia sẻ, xóa/lưu ảnh-video thông thường không bị gate Pro.

### 5.3. Tài khoản thứ ba

- Free được tạo và dùng tối đa 2 session.
- Khi đang có 2 session, nhấn **Add account** mở paywall thay vì dialog nhập tên.
- Guard lặp lại trong `SessionsController.create`; UI guard không được là lớp bảo vệ duy nhất.
- Nếu người dùng từng là Pro và đã có hơn 2 session rồi hết hạn: giữ nguyên dữ liệu local, không tự xóa; session thứ 3 trở đi hiển thị trạng thái khóa và nhấn vào mở paywall.
- Pro vẫn phải tôn trọng capability `multiProfile` của Android System WebView. Mua Pro không thể vượt qua giới hạn kỹ thuật của thiết bị.

### 5.4. Direct Chat và Downloads

- Không gọi paywall tại entry hoặc action.
- Free vẫn có thể thấy ads theo Remote Config hiện tại.
- Pro dùng cùng tính năng nhưng toàn bộ ads bị tắt bởi lớp entitlement chung.

## 6. File dự kiến thay đổi khi bắt đầu code

| Khu vực | Thay đổi dự kiến |
|---|---|
| `lib/core/purchases/` | Config, gateway, models, subscription service |
| `lib/features/pro/` | Page, controller, widgets và UI state |
| `lib/core/di/di.dart`, `lib/main.dart` | Đăng ký/khởi tạo billing trước ads |
| `lib/core/router/` | Thêm route Pro và route guard |
| `lib/features/home/` | CTA Pro và gate Deleted/Status |
| `lib/features/sessions/` | Giới hạn Free 2 tài khoản, khóa session 3+ |
| `lib/features/statuses/` | Guard route và save action |
| `lib/core/ads/` | Chặn/preload/dispose ads theo entitlement |
| `lib/core/localization/` | Chuỗi paywall, lỗi mua, restore, trạng thái khóa |
| `test/` | Unit/widget tests cho billing, gate, ads và UI |

Không chỉnh Supabase vì dự án hiện không có dependency hay service Supabase. `pubspec.yaml` đã có `in_app_purchase: ^3.3.1`; Android manifest cũng đã có `com.android.vending.BILLING`, nên không cần thêm một Billing SDK native thứ hai.

## 7. Thứ tự triển khai

### P1 — Billing core

- Tạo config với hai product ID trống.
- Tạo gateway/service, purchase listener, query, restore, purchase, complete và error mapping.
- Chọn đúng weekly/yearly offer; ưu tiên offer free `P3D` nếu user đủ điều kiện.
- Đăng ký dependency và bảo đảm service sống suốt vòng đời app.

Tiêu chí qua bước: service có test cho available/unavailable, missing IDs, purchased, restored, pending, canceled, error và complete purchase.

### P2 — Paywall UI

- Dựng UI theo artwork và bố cục mục 2.
- Kết nối giá store/fallback, trạng thái trial, selected plan, CTA, restore và legal links.
- Bảo đảm màn 320 dp, text scale lớn, tablet và loading/error không overflow.

Tiêu chí qua bước: golden/widget test chính qua; product ID trống không crash và không mở billing flow.

### P3 — Feature gating

- Gate Deleted Messages, Status Saver và tài khoản thứ ba.
- Giữ Direct Chat, Downloads miễn phí.
- Guard cả UI, controller và route/deep-link entry.
- Thêm interstitial sau khi đóng paywall cho Free.

Tiêu chí qua bước: ma trận Free/Pro chạy đúng, không có đường bypass đã biết, không xóa session cũ khi downgrade.

### P4 — Ad-free Pro

- Chặn ads tập trung trong `AdService` và ad widgets.
- Tắt banner Web session.
- Dispose cache/timer ngay sau mua thành công; khởi động ads lại khi entitlement đổi về Free.

Tiêu chí qua bước: Pro không tạo ad platform view, không preload, không show full-screen ad; Free giữ hành vi Remote Config cũ.

### P5 — Kiểm thử và nghiệm thu Play

- Chạy `flutter analyze` và toàn bộ `flutter test`.
- Build Android debug/release phù hợp.
- Test billing bằng Internal testing + license tester, không dùng APK sideload để kết luận purchase hoạt động.
- Test người mới đủ trial, người không còn eligible, cancel trial, pending payment, restore sau reinstall, hết hạn, offline/store unavailable và chuyển weekly/yearly.

Tiêu chí phát hành: giá/trial hiển thị khớp purchase sheet của Google Play; mua/restore đổi entitlement ngay; Pro không còn bất kỳ loại ads nào.

## 8. Test cases bắt buộc

| ID | Tình huống | Kết quả mong đợi |
|---|---|---|
| SUB-01 | Product ID trống | Paywall render fallback, CTA disabled, không crash |
| SUB-02 | Store trả VND | Hiện giá VND đã localized, không hiện USD fallback |
| SUB-03 | Trial P3D eligible | Hiện “3 ngày miễn phí”, purchase dùng đúng offer token |
| SUB-04 | Không eligible trial | Ẩn trial, dùng base plan đủ điều kiện |
| SUB-05 | Purchase pending/cancel/error | Không mở Pro, UI thoát pending đúng |
| SUB-06 | Purchase/restore thành công | `isPro=true`, complete purchase, UI mở khóa ngay |
| GATE-01 | Free nhấn Deleted Messages | Mở paywall; nhấn X yêu cầu interstitial |
| GATE-02 | Free nhấn Status Saver | Mở paywall; không vào route/save được |
| GATE-03 | Free có 0–1 account | Tạo account tiếp theo được |
| GATE-04 | Free đã có 2 account | Add account mở paywall, không tạo session thứ ba |
| GATE-05 | Pro có multi-profile | Tạo và mở account thứ ba được |
| GATE-06 | Hết Pro khi đã có 3+ account | Không xóa dữ liệu; account 3+ bị khóa |
| FREE-01 | Free dùng Downloads/Direct Chat | Dùng được, không thấy paywall |
| ADS-01 | Pro khởi động/foreground/đổi màn | Không preload/show app-open, interstitial, banner, native |
| ADS-02 | Mua Pro khi banner đang hiện | Banner biến mất, cache/timer được giải phóng |
| UX-01 | Màn hẹp + text scale lớn | Cuộn được, CTA/legal không bị che hoặc overflow |

## 9. Điều kiện cần để nghiệm thu purchase thật

Không cần chờ product ID để dựng UI/core/test, nhưng purchase thật chỉ nghiệm thu sau khi có:

1. Weekly product ID và yearly product ID.
2. Base plan + offer trial 3 ngày cho từng gói trong Play Console.
3. Privacy Policy URL và Terms of Service URL dùng cho footer.
4. Bản app trên Internal testing và tài khoản license tester.

## 10. Kết quả triển khai & cập nhật A/B Testing (02/12/2026)

### 10.1. Cấu hình 3 gói Google Play Billing (`SubscriptionConfig`)

| Gói | Product ID | Base Plan ID | Trial Offer ID | Ghi chú |
|---|---|---|---|---|
| **Gói tuần** | `week` | `week` | `3day-free` | Có 3 ngày dùng thử miễn phí nếu user đủ điều kiện |
| **Gói tháng** | `month` | `month` | `3day-free` | Có 3 ngày dùng thử miễn phí, hiển thị giá gạch ngang so sánh `2x` |
| **Gói năm** | `year` | `year` | *(không có)* | Không có trial, hiển thị giá quy đổi tuần và `% tiết kiệm` |

- Legal URLs đã gắn đủ:
  - Privacy Policy: `https://sites.google.com/view/wawebsanner/trang-ch%E1%BB%A7`
  - Terms of Service: `https://sites.google.com/view/term-of-service-web-scanner/trang-ch%E1%BB%A7`
- Không lưu entitlement trên backend/Supabase; Google Play Billing native (`in_app_purchase`) là nguồn sự thật duy nhất.

### 10.2. A/B Testing 2 màn hình Pro qua Firebase Remote Config

Key Remote Config: **`pro_paywall_week_year`** (`BOOLEAN`, trong `remoteconfig.template.json` và `RemoteConfigService`):

| Giá trị | Màn Pro hiển thị | Hành vi nút `TIẾP TỤC` |
|---|---|---|
| `true` *(mặc định / Baseline)* | **Màn Pro 1 (Week & Year)** — 2 thẻ `Gói tuần` và `Gói năm` | Mua `week` hoặc `year` theo thẻ đang chọn |
| `false` *(Variant A)* | **Màn Pro 2 (Month)** — `Dùng thử 3 ngày MIỄN PHÍ, sau đó <giá>/tháng (trước đây là <2x>/tháng)` | Mua gói `month` (tự chọn offer `3day-free` nếu đủ điều kiện) |

**Hướng dẫn tạo A/B Testing trên Firebase Console**:
1. Vào **Firebase Console -> Engage -> A/B Testing -> Create experiment -> Remote Config**.
2. Chọn ứng dụng Android (`com.weappsinc.webscanerpro`).
3. Thêm parameter **`pro_paywall_week_year`**:
   - **Baseline**: `true` (Màn Pro Week & Year)
   - **Variant A**: `false` (Màn Pro Month 3 ngày miễn phí)
4. Chọn mục tiêu đo lường chính (**Primary metric**): **In-app purchase revenue** / **Estimated total revenue** (kết hợp theo dõi các event Analytics bên dưới).

**Firebase Analytics events đã gắn trong `ProController`**:
- `paywall_view`: `{ variant: "week_year" | "month", source: "<ProSource>" }`
- `paywall_purchase_click`: `{ variant: "week_year" | "month", period: "weekly" | "monthly" | "yearly", source: "<ProSource>" }`
- `paywall_close`: `{ variant: "week_year" | "month", source: "<ProSource>" }`

### 10.3. Logic gói Free vs Pro (khớp app gốc)

- **Icon Pro trên Home**: Viền vàng bo tròn, vòng tròn vương miện vàng bên trái + chữ `PRO` kèm hiệu ứng shimmer.
- **Cold Start -> Home**: Free tự động hiện màn Pro; ấn `X` -> hiện Interstitial Ad (`inter_paywall_close`).
- **Tài khoản thứ 2 trở đi (Hard-gate cả Flutter & WebView native)**: Free dùng được 1 tài khoản (`User 1`); bấm **Thêm tài khoản** hoặc chuyển tài khoản thứ 2 trở đi (kể cả trong dropdown của `WebSessionActivity`) sẽ mở màn Pro.
- **Tin nhắn đã xóa (Soft-paywall)**: Free bấm vào -> hiện màn Pro -> ấn `X` -> hiện Interstitial Ad -> vào màn Tin nhắn đã xóa.
- **Lưu trạng thái, Tệp tải xuống, Chat trực tiếp**: Free dùng bình thường có ads.
- **Bản Pro**: Tắt toàn bộ quảng cáo và mở khóa toàn bộ tính năng.

Tài liệu kỹ thuật tham chiếu:

- Google Play Billing integration: <https://developer.android.com/google/play/billing/integrate>
- Google Play subscription lifecycle/offers: <https://developer.android.com/google/play/billing/subscriptions>
- Flutter `in_app_purchase`: <https://pub.dev/packages/in_app_purchase>

