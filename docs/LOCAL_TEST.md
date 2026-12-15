# Chạy thử annrh 0.3

## Đăng nhập và giao diện

Chạy Local demo trong Android Studio hoặc `flutter run --dart-define=DEMO_MODE=true`. Màn đầu luôn yêu cầu tài khoản. Dùng `an@annrh.local` / `Annrh123!`. Có thể tự đăng ký email khác; tài khoản local không tồn tại trên Firebase.

Sau đăng nhập: trang giữa là dashboard pastel; vuốt phải sang camera nền đen bên trái, vuốt trái sang hồ sơ. Thanh nổi dưới cùng cũng đổi trang. Không còn mini-game/quảng cáo/điểm thưởng trên điều hướng.

## Ảnh và PhotoBooth

- Đăng annrh mở camera. Cho phép CAMERA, đổi camera/flash nếu thiết bị hỗ trợ, chụp, xem trước, chụp lại hoặc Đăng annrh.
- PhotoBooth chụp 4 ảnh liên tiếp, mỗi ảnh đếm 3 giây; xem dải ghép rồi xác nhận Đăng annrh. Thử ra nền và quay lại để kiểm tra camera lifecycle.
- Không gian ảnh > Thêm ảnh mở picker thư viện. Ảnh được sao chép vào app trước khi lưu bài đăng.
- Khi độc thân vẫn đăng ảnh riêng. Khi ghép cặp, ảnh mới được chia sẻ cho cặp hiện tại. Ảnh riêng trước đó không tự chia sẻ.

## Ghép và chat

Hồ sơ > Người đang ghép > Tạo mã mời. Ghi mã, về Hồ sơ đăng xuất. Đăng nhập `binh@annrh.local` / `Annrh123!`, vào Người đang ghép và nhập mã. Hoặc Hồ sơ > Hệ thống ghép người lạ: bản local chọn một hồ sơ mẫu độc thân; Firebase dùng hàng đợi tự nguyện 5 phút.

Trang chủ > Trò chuyện chỉ có người đang ghép. Khi chưa ghép, chỉ hiện lựa chọn ghép bằng mã/hệ thống; không có danh bạ tùy ý. Hủy cặp ở quản lý kết nối sẽ ngắt chat hai phía và cặp mới có lịch sử riêng.

Người kia đăng ảnh > tài khoản bạn vào Lịch sử hoặc lịch ngày để mở ảnh > thả cảm xúc hoặc nhập trả lời. Trả lời xuất hiện trong chat với đường dẫn về khoảnh khắc gốc. Không được phản ứng/trả lời ảnh của người ngoài cặp hoặc cặp đã hủy.

## Lịch và cây ảnh

Kỷ niệm có tháng trước/sau; chạm ngày xem ảnh đã đăng. Không gian ảnh tạo cây lớn, mỗi ngày một lá từ ảnh cuối ngày, kéo/chụm để xem, chạm lá mở ảnh. Nhiều ảnh cùng ngày không bị xóa, vẫn có trong album/lịch. Cây là giao diện collage tương tác, chưa xuất file PNG/chia sẻ ra app ngoài.

## Streak và lưu trữ

Cả hai gửi một tin hoặc ảnh trong ngày: streak=1. Thêm tương tác cùng ngày không tăng lại. Hồ sơ > Công cụ thử local > tiến ngày: hoàn thành tiếp để thành 2; bỏ một ngày thiếu tương tác đã kết thúc thì về 0. Đồng hồ mô phỏng chỉ có local, không áp dụng Firebase.

Session cũ v0.2 được migrate giữ cặp/chat/ảnh, nhưng phải đăng nhập lại. JSON/ảnh local tồn tại khi đóng mở app; gỡ app/xóa app data sẽ mất. Không có đổi vai bỏ qua đăng nhập. Mật khẩu tài khoản mẫu chỉ để thử, không dùng cho tài khoản thật.

## Backend Emulator

`scripts/firebase-local.ps1` chạy Auth/Functions/Firestore/Storage. Android Studio chọn Firebase Emulator hoặc chạy flag trong README. Đăng ký hai tài khoản Firebase Emulator khác nhau để thử; cloud/local có dữ liệu tách riêng. Dừng Emulator mặc định không export database, dữ liệu thử server sẽ mất; muốn giữ cần export/import Emulator theo tài liệu Firebase.
