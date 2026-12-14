# Cấu hình Firebase Android/iOS

Hiện **DEMO_MODE=true**, chưa có Firebase project thật. Không có credential giả. `lib/firebase_options.dart` là placeholder, FlutterFire CLI sẽ thay thế toàn bộ file.

## Công cụ

```powershell
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
```

Nếu không tìm thấy `flutterfire`, thêm `%LOCALAPPDATA%\Pub\Cache\bin` vào PATH và mở terminal mới. Tạo/chọn project trong Firebase Console; chọn region và đánh giá chi phí Storage/Functions trước khi bật billing. Bản local chưa triển khai dịch vụ trả phí nào.

| Nền tảng | Định danh hiện tại |
| --- | --- |
| Android applicationId | com.coupleapp.couple_app |
| iOS bundle ID | com.coupleapp.coupleApp |

Nếu muốn đổi ID, đổi native project trước khi đăng ký Firebase apps.

## Kết nối

Chạy từ thư mục gốc dự án bằng tài khoản có quyền truy cập project:

```powershell
flutterfire configure --project=YOUR_PROJECT_ID --platforms=android,ios --android-package-name=com.coupleapp.couple_app --ios-bundle-id=com.coupleapp.coupleApp
flutter run --dart-define=DEMO_MODE=false
```

Kiểm tra thay đổi firebase.json, Gradle và native config; chọn đúng apps khớp định danh. Trên Firebase Console:

1. Authentication > Sign-in method > bật **Email/Password**. Form login/register và AuthRepository đã có.
2. Tạo Firestore ở region đã chọn. Starter chỉ cho user đọc profile của mình, chưa có client tạo/sửa profile. Profile thiếu = độc thân, không phải lỗi đăng nhập.
3. Storage chỉ cần khi triển khai ảnh. Rules hiện chặn mọi truy cập.
4. Functions mặc định `asia-southeast1`; backend sau này phải cùng region, hoặc truyền `--dart-define=FUNCTIONS_REGION=...`.

Đăng ký thành công sẽ vào màn chính Firebase. Luồng ghép cặp/chat/ảnh/streak hiện chạy local qua LocalSessionController; cần backend/repository Firebase riêng. Không port đồng hồ mô phỏng hoặc quyền đổi hồ sơ local vào production.

## Android Studio

- Mở thư mục gốc có pubspec.yaml, cài plugin Flutter/Dart. Chọn cấu hình **Firebase (configure first)** sau khi hoàn tất CLI.
- minSdk **24**; quyền Internet đã thêm vào main manifest cho cả release.
- Xác nhận `android/app/google-services.json` khớp applicationId và native Gradle đã được FlutterFire cấu hình. Nếu phải thêm Google Services plugin thủ công, dùng hướng dẫn FlutterFire hiện tại.
- Emulator có Google Play hoặc điện thoại có Play Services. Email/password không cần SHA fingerprint; thêm SHA debug/release khi triển khai Google Sign-In/phone auth.
- Khi làm push: xin quyền Android 13+ có chủ đích bằng FirebaseMessaging.requestPermission, tạo icon/channel và xử lý tap/deep link.
- Camera đã triển khai local, enableAudio=false, có quyền CAMERA và xử lý từ chối/lifecycle. Firebase upload/metadata chưa nối.

## iOS — cần Mac + Xcode

Windows không build hoặc kiểm chứng iOS được. Source iOS sẵn, deployment target hiện **15.0**.

1. Cài Flutter cùng phiên bản, Xcode và dependency native theo `flutter doctor`. Chạy lại FlutterFire trên Mac nếu cấu hình iOS chưa sinh đầy đủ.
2. Mở `ios/Runner.xcworkspace`, chọn Team ở Signing & Capabilities, kiểm tra bundle ID.
3. Kiểm tra `GoogleService-Info.plist` trong Runner và target membership.
4. FCM: bật **Push Notifications** và **Background Modes > Background fetch / Remote notifications**.
5. Firebase Console > Project Settings > Cloud Messaging: upload APNs `.p8`, Key ID và Apple Team ID. Không commit `.p8`.
6. Khi làm NotificationService: xin quyền đúng thời điểm; đợi APNs token sẵn sàng trước API FCM cần token; lưu token theo thiết bị, refresh và bỏ liên kết khi sign out.
7. Background handler phải top-level, có `@pragma('vm:entry-point')`, khởi tạo Firebase trong handler. Starter chưa đăng ký handler vì chưa có luồng push.
8. Test push trên iPhone thật. Chọn một cách hiện foreground notification để tránh trùng.

## Backend, transaction và múi giờ

- Pair/unpair qua callable Function xác thực UID. Trong cùng transaction kiểm tra hai activeCoupleId, invite chưa dùng/chưa hết hạn; cập nhật couple + cả hai user + invite nguyên tử. Không query ACTIVE rồi ghi rời rạc. Client không tự ghi membership.
- Streak đề xuất tính gửi ảnh/tin nhắn, chưa tính mood/mở app. Backend dùng giờ server theo ngày lịch `Asia/Ho_Chi_Minh`, không phải cửa sổ 24 giờ. Cả hai tương tác mới tăng một lần/ngày. Sau ngày thiếu tương tác, streak hiệu lực bằng 0; tính lại khi đọc/ghi, không dựa vào timer client.
- Callable/trigger có thể retry; dùng event ID và daily document để idempotent. Transaction tránh hai event cùng tăng streak.
- Router chỉ là UX. Rules mới bảo vệ ảnh/chat: membership, trạng thái ACTIVE, schema và ownership. FCM token phải riêng tư. Starter rules chưa cho truy cập feature mới; viết emulator rule tests trước khi mở quyền/deploy.
- Gửi FCM từ Admin SDK trong backend, không đặt server key/service account trong Flutter.

firebase.json có port Emulator Suite nhưng app **chưa nối emulator**. Cần thêm môi trường riêng gọi useAuthEmulator/useFirestoreEmulator/useStorageEmulator/useFunctionsEmulator trước SDK; Android emulator truy cập host qua `10.0.2.2`. Bản demo local không phải Firebase Emulator Suite.

Nguồn chính thức:

- https://firebase.google.com/docs/flutter/setup
- https://firebase.google.com/docs/cloud-messaging/flutter/get-started
- https://firebase.google.com/docs/firestore/manage-data/transactions
- https://firebase.google.com/docs/firestore/solutions/presence
