# codeplus audio — iPhone

Thuyết minh tiếng Việt chạy ngay trên iPhone (VieNeu-TTS v3 Nano qua ONNX Runtime), chuyển từ bản Android của codeplus audio.

## Dựng
Mỗi lần đẩy mã lên, GitHub Actions (máy Mac) sẽ:
1. biên dịch lõi `Core/` và so phần chuẩn hoá chữ + phiên âm với bản Android (`Tests/fixtures/g2p_cases.tsv`);
2. tải mô hình, đọc thử một đoạn và đính kèm âm thanh (`am-thanh-thu`);
3. dựng `codeplus-audio.ipa` (chưa ký) — tải ở mục **Actions › lần chạy mới nhất › Artifacts**.

## Cài lên iPhone (Windows)
1. Cài **iTunes** (bản tải từ apple.com, không phải Microsoft Store) và **Sideloadly** (sideloadly.io).
2. Cắm iPhone vào máy, bấm *Tin cậy* trên iPhone.
3. Mở Sideloadly, kéo `codeplus-audio.ipa` vào, nhập Apple ID, bấm **Start**.
4. Trên iPhone: *Cài đặt › Cài đặt chung › VPN & Quản lý thiết bị* → tin cậy Apple ID của mình.
5. iOS 16 trở lên: *Cài đặt › Quyền riêng tư & Bảo mật › Chế độ nhà phát triển* → bật, khởi động lại.
Apple ID miễn phí: app chạy 7 ngày, sau đó mở Sideloadly bấm Start lại (dữ liệu và mô hình vẫn giữ).
