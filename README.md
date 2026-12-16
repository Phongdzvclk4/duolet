# duolet — Flutter + Supabase / Firebase

Bản web dùng thử: [Mở duolet](https://phongdzvclk4.github.io/duolet/) · [Mã QR và hướng dẫn nhóm thử](docs/WEB_TRIAL.md).

Backend online hiện tại dùng **Supabase**. Đã có project thật tại Singapore, database/RLS/private Storage và Edge Function tải media. Trong Android Studio chọn **Supabase online**, hoặc chạy:

```powershell
flutter run --dart-define-from-file=config/supabase.local.json
```

Xem [SUPABASE.md](docs/SUPABASE.md) để đăng ký, triển khai và bàn giao. Đăng ký gồm ngày sinh và giới tính, vào app ngay không cần xác nhận email. Local demo và Firebase Emulator bên dưới vẫn giữ riêng. Push nền chưa hoàn tất.

Phiên bản 0.3.0: giao diện theo ảnh tham khảo của người dùng, ba trang vuốt ngang **Camera / Trang chủ / Chat**. Trang chủ có Đăng ảnh, PhotoBooth, Không gian ảnh, Kỷ niệm và Trò chơi; Hồ sơ mở từ avatar.

## Chạy local ngay

Flutter 3.50.1 / Dart 3.14, Android Studio + Flutter/Dart plugin, emulator hoặc điện thoại Android.

```powershell
flutter pub get
flutter run --dart-define=DEMO_MODE=true
```

Mở thư mục này trong Android Studio, chọn Local demo và Run. **Bắt buộc đăng nhập** trước khi vào app. Tài khoản mẫu: `an@annrh.local`, `binh@annrh.local`, `chi@annrh.local`; cùng mật khẩu thử `Annrh123!`. Hoặc đăng ký tài khoản local mới. Muốn thử vai người kia, đăng xuất ở Hồ sơ rồi đăng nhập tài khoản còn lại.

## Đã có

- Poster trang chủ vuốt ngang từng ảnh, có số thứ tự; nhãn đăng ảnh thống nhất.
- Phá tàu offline 2 người trên một máy: giao diện xanh/cam, 5 tàu 2/3/3/4/5 ô, giữ kéo/chạm xoay/đặt ngẫu nhiên; bắn trúng giữ lượt, trượt đổi lượt.

- Đăng nhập/đăng ký, sửa tên/ngày sinh và đăng xuất; chế độ local lưu derivation PBKDF2 có salt cho tài khoản tự tạo, không lưu mật khẩu rõ.
- Camera thật dạng nền đen/khung bo tròn, flash, đổi camera, preview, chụp lại, Đăng ảnh.
- PhotoBooth chụp 4 khung, đếm ngược 3 giây mỗi khung và ghép thành một JPEG dải ảnh.
- Đăng ảnh độc thân được; ảnh chỉ chia sẻ với cặp tại thời điểm đăng, không chia sẻ ngược ảnh riêng trước đó.
- Album, lịch theo tháng/ngày, không gian cây ảnh có pan/zoom; mỗi ngày lấy ảnh cuối làm một lá, các ảnh còn lại vẫn xem trong lịch/album.
- Ghép bằng mã, hủy cặp, hệ thống ghép người lạ tự nguyện. Chat chỉ với kết nối ACTIVE hiện tại.
- Cảm xúc ảnh, trả lời ảnh vào chat có tham chiếu về bài đăng.
- Streak: cả hai gửi tin/ảnh cùng ngày UTC+7 mới tăng, đếm một lần/ngày, bỏ ngày thiếu thì reset hiệu lực.
- Backend Cloud Functions, Firestore/Storage rules và client Firebase đã nối; FCM đăng ký FID, unlink khi logout, trigger tin nhắn. Push thật/iOS còn cần kiểm chứng trên project thật.

## Firebase Emulator — backend thật trên máy

Cài Node 22 LTS (máy hiện tại chạy Node 24, Emulator dùng host Node và có cảnh báo khác runtime deploy), Java 25+, Firebase CLI 15.39.0. Script Windows tự chọn JBR có sẵn trong Android Studio.

```powershell
npm install -g firebase-tools@15.39.0
npm ci --prefix functions
.\scripts\firebase-local.ps1
```

Giữ terminal server mở. Terminal thứ hai:

```powershell
flutter run --dart-define=DEMO_MODE=false --dart-define=USE_FIREBASE_EMULATORS=true
```

Hoặc cấu hình Android Studio **Firebase Emulator**. Đăng ký tài khoản mới trong app; đây là Firebase Auth Emulator, không dùng tài khoản local mẫu. Android emulator dùng host `10.0.2.2`. Điện thoại thật cần đổi `FIREBASE_EMULATOR_HOST` sang IP LAN, cấu hình bind/network thích hợp; script hiện ưu tiên localhost cho emulator Android.

## Firebase online

Đã tạo Google Cloud project `annrh-couple-20261214` dưới tài khoản người dùng. Google trả **403 PERMISSION_DENIED** khi addFirebase; project chưa được kích hoạt Firebase, chưa deploy. Cần chủ tài khoản hoàn tất trong Firebase Console. Chưa bật billing hoặc triển khai dịch vụ tính phí.

Khi project sẵn sàng, xem [FIREBASE.md](docs/FIREBASE.md) và [BACKEND.md](docs/BACKEND.md). Cloud Storage và Functions online yêu cầu Blaze/billing; thao tác này cần chủ tài khoản thực hiện. `firebase_options.dart` vẫn là placeholder cho project thật, còn cấu hình Emulator là demo rõ ràng và chỉ dùng khi flag bật.

## Kiểm tra / bàn giao

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
.\scripts\firebase-local.ps1 -Mode rules
.\scripts\firebase-local.ps1 -Mode app
flutter test integration_test/local_flow_test.dart -d emulator-5554 --dart-define=DEMO_MODE=true
flutter build apk --debug --dart-define=DEMO_MODE=true
```

Backend test chạy trực tiếp với Firestore/Storage Emulator. App test chạy toàn luồng Android + Auth/Functions/Firestore/Storage. Camera test cần CAMERA được cấp và AVD camera hoạt động. Sau integration test, chạy lại flutter run/build entrypoint thường trước khi bàn giao APK.

- [Kịch bản dùng thử](docs/LOCAL_TEST.md)
- [Trạng thái bàn giao](docs/HANDOFF.md)
- [Schema, API, rules, giới hạn](docs/BACKEND.md)

Mã nguồn: [Phongdzvclk4/duolet](https://github.com/Phongdzvclk4/duolet), nhánh `main`. CI kiểm tra Flutter, Firebase và PostgreSQL/Supabase. Xem `docs/HANDOFF.md` để biết những kiểm tra đã chạy thực tế và phần còn lại.
