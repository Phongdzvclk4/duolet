# Firebase Android/iOS — annrh 0.3

Code backend và client đã có. Đã chạy end-to-end với Firebase Emulator. Google Cloud project **annrh-couple-20261214** đã tạo, nhưng addFirebase đang trả 403 PERMISSION_DENIED. Project online chưa được kích hoạt Firebase, chưa tạo database/bucket, chưa deploy. Chủ tài khoản cần mở Firebase Console, kiểm tra account/quyền và hoàn tất activation/điều khoản. Chưa bật billing.

## Local hoặc Emulator

- File demo: `flutter run --dart-define=DEMO_MODE=true`, dùng account local mẫu hoặc đăng ký local.
- Backend Emulator: `npm ci --prefix functions`, `scripts/firebase-local.ps1`; rồi `flutter run --dart-define=DEMO_MODE=false --dart-define=USE_FIREBASE_EMULATORS=true`.
- Android emulator host 10.0.2.2, các cổng Auth9099/Firestore8080/Functions5001/Storage9199. Project demo-annrh. Chỉ cấu hình demo dùng placeholder options, không chạm Firebase online.
- Máy Windows đang có JBR Java25 trong Android Studio; script chọn JBR cho Emulator, không đổi Java toàn máy.

## Kích hoạt project thật

Sau khi account có thể addFirebase:

```powershell
firebase projects:addfirebase annrh-couple-20261214
dart pub global activate flutterfire_cli
flutterfire configure --project=annrh-couple-20261214 --platforms=android,ios --android-package-name=com.coupleapp.couple_app --ios-bundle-id=com.coupleapp.coupleApp
```

Nếu FlutterFire không trên PATH, thêm `%LOCALAPPDATA%\Pub\Cache\bin` rồi mở terminal mới. CLI thay lib/firebase_options.dart placeholder bằng config thật. Không chép service-account hoặc tokens CLI vào code.

Trong Console: bật Authentication Email/Password, tạo Firestore region phù hợp (Functions asia-southeast1), tạo Storage bucket. **Cloud Storage và Functions online yêu cầu Blaze/billing**; chủ tài khoản cần tự chấp thuận và liên kết billing trước. Xem BACKEND.md trước deploy.

```powershell
npm ci --prefix functions
firebase deploy --project annrh-couple-20261214 --only firestore,storage,functions
flutter run --dart-define=DEMO_MODE=false
```

Các lệnh deploy trên là hướng dẫn khi quyền/billing đã sẵn sàng, chưa được thực thi. DEMO_MODE=false không tự fallback sang file local khi backend lỗi. Auth users/ảnh demo không tự migrate lên cloud.

## Android

- Application ID com.coupleapp.couple_app; minSdk24; app name annrh.
- Android Studio mở thư mục gốc có pubspec.yaml. Các run configs Local demo, Firebase Emulator và Firebase (configure first).
- CAMERA và INTERNET đã khai báo; gallery dùng Android Photo Picker, không xin quyền đọc toàn bộ storage. debug manifest cho phép HTTP để tới Emulator, release không có override này.
- Kiểm tra google-services.json khớp ID, Gradle do FlutterFire cấu hình. Email/password không cần SHA. Thêm SHA khi làm Google Sign-In/phone auth.
- Native camera đã test trên Android emulator; cần test thêm máy thật, camera trước/sau, flash unsupported và từ chối quyền.
- Notifications: Hồ sơ > Bật thông báo. Firebase Messaging17 dùng register/onRegistered (FID), Admin14 sendEachForMulticast với fids. Thiết bị lưu riêng dưới user, unlink trước logout. Foreground hiển thị SnackBar, tap đi qua conversation guard. Push online chưa được xác nhận.

## iOS — cần Mac, Xcode và iPhone thật

Bundle ID com.coupleapp.coupleApp, deployment target15.0. Windows chưa build/test iOS.

1. Cài Flutter cùng phiên bản và dependency native theo flutter doctor. Chạy lại FlutterFire nếu phần iOS chưa sinh đầy đủ.
2. Mở ios/Runner.xcworkspace, chọn Team ở Signing & Capabilities, xác nhận bundle ID và GoogleService-Info.plist thuộc Runner.
3. Camera và PhotoLibrary usage descriptions đã có. enableAudio=false, không ghi âm/video.
4. FCM: bật Push Notifications, Background Modes > Background fetch/Remote notifications. Upload APNs .p8, Key ID và Team ID vào Firebase Cloud Messaging. Giữ .p8 ngoài Git.
5. Đợi APNs token sẵn sàng trước đăng ký FCM. Background handler top-level đã có; cần test foreground/background/killed state, initial notification và token lifecycle trên project thật.
6. Simulator không camera có thể báo chưa sẵn sàng; HEIC/picker cần iPhone thật. Emulator backend trên iOS dùng FIREBASE_EMULATOR_HOST=127.0.0.1 và cấu hình local-network/ATS phù hợp Debug, không mở exception chung cho Release.

## Backend security và streak

Pair/unpair dùng transaction cập nhật hai user/couple. Chat/reactions/posts viết qua callable xác thực actor; Firestore/Storage rules kiểm tra member cặp ACTIVE. Streak dùng ngày server Asia/Ho_Chi_Minh, daily set + transaction, không lấy giờ/count từ client. Read history/quyền partner thu hồi sau unpair. RequestId giúp chống đếm/gửi trùng khi retry. Contracts, test command và giới hạn production trong BACKEND.md.

Nguồn chính thức:

- https://firebase.google.com/docs/flutter/setup
- https://firebase.google.com/docs/functions/get-started
- https://firebase.google.com/docs/rules/unit-tests
- https://firebase.google.com/docs/cloud-messaging/flutter/get-started
- https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024
