# App CodePlus Sách (Android + iOS)

App Flutter dùng **chung dữ liệu với web sach.codeplus.vn** qua API `codeplus/v1/app/*`
(plugin codeplus-core ≥ 2.10.17). App KHÔNG nối thẳng vào database: mọi sách, giá, đơn hàng
đều nằm trên host. Bạn đăng sách bằng tool như cũ → app tự có ngay.

Chức năng bản 1.0: Trang chủ (slide, chuyên mục, sách mới, xem nhiều, combo) · Thư viện (tìm,
lọc chuyên mục, sách lẻ/combo, sắp xếp) · Chi tiết sách (album, giá HS/SV/GV, đọc thử phóng to,
mục lục, các cuốn trong combo) · Giỏ hàng · Thanh toán QR SePay (tự xác nhận, email gửi link PDF)
· Của tôi (đơn đã đặt, tủ sách, hotline/Zalo).

## 1. Cập nhật web trước
Cài gói `codeplus-sach-2.10.17.zip` như mọi lần. Kiểm tra trên trình duyệt:
`https://sach.codeplus.vn/?rest_route=/codeplus/v1/app/home` → thấy dữ liệu JSON là được.

## 2. Đưa mã nguồn lên GitHub (riêng tư)
Tạo repo private `codeplus-sach-app`, tải toàn bộ thư mục này lên (không cần thư mục android/ios —
Codemagic tự tạo bằng `flutter create` rồi `tool/patch_platform.py` sửa tên, mã `vn.codeplus.sach`).

## 3. Codemagic (build trên Mac của họ – không cần máy Mac)
1. Vào codemagic.io → đăng nhập bằng GitHub → Add application → chọn repo → chọn "codemagic.yaml".
2. **Android keystore** (làm 1 lần, GIỮ KỸ file .jks và mật khẩu – mất là không cập nhật app được):
   `keytool -genkey -v -keystore codeplus.jks -keyalg RSA -keysize 2048 -validity 10000 -alias codeplus`
   Codemagic → Teams → Code signing identities → Android keystores → Upload, reference name: `codeplus_keystore`.
3. **Google Play**: Play Console → tạo app "CodePlus Sách" → Setup → API access → tạo service account
   (quyền Release manager) → tải file JSON. Codemagic → Environment variables → nhóm `google_play`,
   biến `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS` = nội dung file JSON (đánh dấu Secret).
   Lần đầu Google bắt tải tay 1 file .aab: chạy workflow **Android – Google Play** (bỏ phần publishing
   nếu báo lỗi), tải .aab ở Artifacts, upload vào Internal testing.
4. **App Store**: App Store Connect → Users and Access → Integrations → App Store Connect API → tạo key
   (quyền App Manager), tải file .p8, ghi Issuer ID + Key ID. Codemagic → Teams → Integrations →
   Developer Portal → Add key, đặt tên `codeplus_asc`.
   App Store Connect → My Apps → (+) New App, Bundle ID `vn.codeplus.sach` (tạo ở Certificates, IDs &
   Profiles nếu chưa có), tên "CodePlus Sách".
5. Bấm **Start new build** → chọn workflow:
   - `android-apk`: ra file APK cài thử ngay trên điện thoại Android (không cần ký).
   - `android`: ra .aab, tự đẩy lên Google Play (Internal testing, bản nháp).
   - `ios`: ra .ipa, tự đẩy lên TestFlight.

## 4. Lưu ý duyệt app
- Sách PDF là **hàng số**: Apple có thể yêu cầu dùng In‑App Purchase. Nếu bị từ chối (Guideline 3.1.1),
  phương án: bản iOS chỉ cho xem + đọc thử, nút "Mua" mở trang web (hoặc nộp kèm giải thích bán cho
  giáo viên/trường). Google Play cho phép thanh toán ngoài với sản phẩm dùng ngoài app (PDF qua email).
- Cần URL Chính sách bảo mật: dùng trang chính sách trên web.
- Đổi phiên bản: sửa `version:` trong `pubspec.yaml` và `kAppVersion` trong `lib/config.dart`.

## Cấu trúc
```
lib/main.dart            khung app + 4 tab
lib/api.dart             gọi API web
lib/models.dart          dữ liệu
lib/cart.dart            giỏ hàng + đơn đã đặt (lưu trên máy)
lib/screens/*.dart       các màn hình
tool/patch_platform.py   sửa android/ios sau flutter create
codemagic.yaml           cấu hình build
```
