GS334 PRINT HUB IPHONE — BẢN SẴN SÀNG BUILD
==========================================

MỤC ĐÍCH
- iPhone nhận lệnh in từ GS334 Cloud.
- iPhone gửi dữ liệu Raster ESC/POS trực tiếp tới máy in LAN 192.168.1.150:9100.
- Không cần PC Gateway khi Print Hub đang mở tại tiệm.

CHỨC NĂNG ĐÃ CÓ
- Đăng nhập đúng API GS334 Cloud.
- Lưu token trong Keychain của iPhone.
- Heartbeat Print Gateway.
- Nhận /api/print/jobs/next mỗi 2 giây.
- In Raster nhiều liên, feed và cắt đúng cấu hình hiện tại.
- In rawBase64 cho các lệnh khác.
- Xác nhận printed/failed về Cloudflare.
- Tự tiếp tục khi quay lại app.
- Giữ màn hình sáng khi Hub đang chạy.
- In phiếu thử qua TCP 9100.

TẠO IPA KHI KHÔNG CÓ MAC
1. Tạo repository GitHub mới, chọn Private hoặc Public đều được.
2. Dùng GitHub Desktop hoặc Git trên Windows để đưa TOÀN BỘ project lên repo.
   Quan trọng: phải có thư mục .github/workflows/build.yml.
3. Trên GitHub mở tab Actions.
4. Chọn “Build GS334 Print Hub”.
5. Bấm Run workflow > Run workflow.
6. Chờ job ios_unsigned xanh hoàn toàn.
7. Kéo xuống Artifacts và tải “GS334-Print-Hub-iPhone-Unsigned-IPA”.
8. Giải nén artifact, lấy GS334PrintHub-unsigned.ipa.
9. Cắm iPhone vào Windows, mở Sideloadly, kéo IPA vào, nhập Apple ID và bấm Start.
10. Trên iPhone bật Developer Mode và cho phép Local Network khi app hỏi.

LƯU Ý QUAN TRỌNG
- Apple ID miễn phí thường phải ký lại app định kỳ khoảng 7 ngày.
- iOS có thể tạm dừng app khi xuống nền/khóa màn hình lâu. Muốn làm Gateway ổn nhất, để app mở và cắm sạc tại tiệm.
- Điện thoại phải cùng Wi-Fi/LAN với máy in.
- Không đưa mật khẩu vào source hoặc GitHub.

THÔNG SỐ MẶC ĐỊNH
Cloud: https://appgs334.giatsay334-7d8.workers.dev
Printer IP: 192.168.1.150
Port: 9100
