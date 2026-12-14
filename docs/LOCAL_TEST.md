# Thử toàn bộ app local

Chạy `flutter run --dart-define=DEMO_MODE=true` hoặc chọn Local demo trong Android Studio. Không cần Firebase hay mạng. Cài cập nhật APK bằng `adb install -r` giữ dữ liệu cũ.

## Ghép hai hồ sơ

1. Chọn An ở góc trên màn chính.
2. Kết nối người ấy > Tạo mã mời mới, ghi nhớ 6 chữ số.
3. Bấm tên góc trên > Dùng hồ sơ Bình.
4. Nhập mã của An > Chấp nhận và ghép cặp.

Mã dùng một lần, hiệu lực 24 giờ theo đồng hồ thử. Tạo mã mới thay mã cũ cùng người. Không tự ghép, dùng mã sai/hết hạn hoặc ghép thêm khi đã có cặp. Chi là hồ sơ thứ ba để thử ràng buộc 1-1.

## Chat

Về màn chính > Trò chuyện, gửi tin từ Bình. Đổi sang An ngay trong chat để xem và trả lời. Đóng/mở app để kiểm tra dữ liệu còn nguyên. Đổi sang Chi sẽ về trang ghép cặp, không xem được chat An/Bình. Bản nháp được xóa khi đổi hồ sơ/cặp để tránh gửi nhầm.

## Camera và ảnh

Vào Khoảnh khắc > Chụp khoảnh khắc mới hoặc nút camera trong chat. Cho phép camera, chụp, xem trước, thử Chụp lại rồi Gửi ảnh. Ảnh chỉ được gửi khi xác nhận; có trong album và chat của cả hai. Đổi vai hoặc đóng/mở app để kiểm tra.

Nếu từ chối quyền, màn hình có hướng dẫn/thử lại. Khi OS không hỏi lại, bật camera trong Cài đặt ứng dụng rồi quay lại. Thử ra Home/đa nhiệm rồi trở về preview: camera đóng/mở theo lifecycle. Không ghi âm/video.

AVD cần camera Emulated/Virtual scene hoặc webcam. iOS cần Mac/Xcode; simulator không camera sẽ báo chưa sẵn sàng.

## Streak

1. Cả hai gửi một tin hoặc ảnh cùng ngày: màn chính hiển thị 1 ngày bên nhau, hôm nay 2/2.
2. Gửi thêm không tăng lại. Ghép cặp, tạo mã, mở app, đổi hồ sơ hoặc chơi game không được tính.
3. Thử ngày tiếp theo > xác nhận: ngày mới lại 0/2, streak hôm qua vẫn giữ khi ngày mới chưa kết thúc.
4. Cả hai tương tác ngày mới: streak tăng thành 2.
5. Tiến hai ngày mà không đủ tương tác ở ngày giữa: streak về 0. Hoàn thành ngày mới bắt đầu từ 1.

Đồng hồ dùng chung cả ba hồ sơ, chỉ đi tới, không đổi giờ điện thoại. Ngày thật vẫn trôi cộng số ngày mô phỏng đã lưu. Múi giờ UTC+7 (Asia/Ho_Chi_Minh), UI cập nhật khoảng 20 giây/lần, ghi dùng thời điểm mới nhất. Mã mời cũng hết hạn theo đồng hồ này.

## Hủy và ghép lại

Quản lý kết nối > Hủy kết nối > xác nhận. Cả hai trở về độc thân. Cặp mới luôn có couple ID riêng, chat/album rỗng và streak mới. Lịch sử cặp cũ giữ trong file local nhưng không mở qua giao diện cặp mới.

## Lưu trữ và giới hạn

- Session JSON/ảnh nằm trong Application Support/couple_demo_v1. Ảnh được copy khỏi camera cache trước khi xác nhận gửi thành công; snapshot lưu filename tương đối.
- Một writer, chặn thao tác trùng khi lưu; ghi file .next rồi rename. Lỗi ghi phục hồi state cũ, báo SnackBar. Dữ liệu hỏng báo lỗi/thử lại, không tự xóa.
- Không auth thật, đồng bộ hai máy hay backup cloud. Gỡ app/xóa app data mất dữ liệu. Local không có bảo mật giữa hồ sơ mẫu.
- Mini-game/danh sách món ăn dùng chung giữa ba hồ sơ mô phỏng.
- Mood/presence/push chưa triển khai. Chat chưa phân trang vì dùng thử local.

## Kiểm tra tự động

```powershell
flutter analyze
flutter test
flutter build apk --debug --dart-define=DEMO_MODE=true
```

Integration test dùng thư mục dữ liệu riêng và không sửa session demo. Cần camera khả dụng và đã cấp quyền trên Android. Sau khi cài APK mới:

```powershell
adb -s emulator-5554 shell pm grant com.coupleapp.couple_app android.permission.CAMERA
flutter test integration_test/local_flow_test.dart -d emulator-5554 --dart-define=DEMO_MODE=true
```

Test UI ghép cặp, đổi vai, gửi tin, chụp/gửi ảnh thật, đọc lại snapshot và kiểm tra streak. Chạy lại flutter run sau test để cài entrypoint app thường. CI chạy unit/widget tests, camera test cần thiết bị/emulator.
