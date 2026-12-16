# Dùng thử duolet bằng mã QR

Link: https://phongdzvclk4.github.io/duolet/

![Mã QR duolet](duolet-qr.png)

Gửi link hoặc ảnh QR cho nhóm khoảng 10 người. Quét QR rồi mở bằng Chrome trên Android hoặc Safari trên iPhone; nếu đang trong Zalo/Facebook, chọn mở bằng trình duyệt. Mỗi người đăng ký bằng email, mật khẩu, tên, ngày sinh, giới tính. Đăng ký vào ngay, không cần email xác nhận. Hai người ghép bằng mã mời trong Chat/Hồ sơ. Mỗi tài khoản chỉ có một cặp ACTIVE. Link public không có khóa cứng chỉ 10 người, nhưng ảnh/chat vẫn theo quyền tài khoản và cặp đang ghép.

Camera cần quyền từ trình duyệt và HTTPS. Có thể chọn ảnh từ thư viện qua Lịch sử ảnh. Web và Android dùng chung Supabase thật. Trình duyệt giữ phiên đăng nhập trên thiết bị, không chia sẻ mật khẩu cho cả nhóm. Có thể thêm vào màn hình chính để mở thuận tiện; web vẫn cần mạng để xác thực và đồng bộ. Push nền trên Supabase chưa có.

Caption và vị trí là tùy chọn trước khi đăng; vị trí do người đăng chủ động chọn trên bản đồ OpenStreetMap mở sẵn khu vực Việt Nam, không tự lấy GPS. Ảnh người đang ghép xuất hiện dưới Camera và trên trang chủ; có trả lời theo bài ảnh và thả cảm xúc. Hôm nay ăn gì mở trực tiếp chọn món đi date, Kỷ niệm nằm cuối trang chủ.

## Cập nhật bản web

```powershell
.\scripts\publish-web.ps1
```

Script cần Flutter và Git đã đăng nhập đúng repo. Chỉ nhận cấu hình public từ `config/supabase.local.json` (không commit file này), build release với base `/duolet/`, xuất sang nhánh `gh-pages`; GitHub Pages dùng nhánh đó. Mã Flutter nằm ở `main`. Chờ Pages deploy hoàn tất trước khi yêu cầu nhóm refresh. Không đưa server key hoặc fixture test vào build web.

Có thể chạy local:

```powershell
flutter run -d chrome --dart-define-from-file=config/supabase.local.json
```

Các tính năng web được kiểm qua build, unit/widget và test Chrome riêng; chưa thay thế kiểm thử camera/quyền/chia sẻ trên từng mẫu iPhone/Android. Nhóm thử nên báo tên máy/trình duyệt và bước lỗi, không gửi mật khẩu.
