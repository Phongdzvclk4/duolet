# Bàn giao — 14/12/2026

## Mốc hiện tại

**Starter local, chưa phải MVP hoàn chỉnh.** Người dùng chọn local trước; chưa có Firebase project hoặc GitHub remote. Không có auth/presence/streak giả.

Đã có:

- Android/iOS Flutter scaffold, app tên Gần nhau, Riverpod/GoRouter, bootstrap loading/error/retry.
- Stable router, auth guard, /games công khai, /chat và /moments cần activeCoupleId trong Firebase mode.
- AuthRepository và form email/password login/register, disable khi gửi và thông báo lỗi. Chưa kiểm tra live Firebase.
- Màn chính + trang giới thiệu pairing; chat/ảnh là trang chờ rõ ràng.
- Vòng quay có kết quả theo ô, danh sách thêm/xóa/lưu tối đa 12 món qua SharedPreferencesAsync.
- Truth or Dare ba cấp độ và thẻ tiệc vui rút/lật, không lặp trong vòng bộ thẻ đang chọn. JSON mẫu cần biên tập/bổ sung trước phát hành.
- Starter rules khóa ghi, CI format/analyze/test, cấu hình Android Studio và VS Code.

## Phân công hai dev trong bốn tuần

| Tuần | Dev A — Flutter/UI | Dev B — Firebase/backend |
| --- | --- | --- |
| 1 | Auth flow/profile UI, game | Firebase dev, schema, profile/rules/emulator tests |
| 2 | Pair/unpair UI, chat phân trang | Invite/pair/unpair transactions, permissions |
| 3 | Camera/lifecycle, upload retry, gallery | Storage validation, FCM trigger, streak idempotent |
| 4 | Tích hợp, offline/error, thiết bị thật | Test cạnh tranh, reset ngày, quyền truy cập, vận hành |

Dev A sở hữu presentation; Dev B sở hữu functions/rules/backend contracts. Thống nhất models/repository trước khi sửa để giảm conflict. functions/ chưa tạo vì backend chưa được viết.

## Việc tiếp theo

1. Chọn Firebase dev project và GitHub private repo. Đổi app ID trước đăng ký nếu muốn.
2. Chốt schema users/{uid} (activeCoupleId do server quản lý), couples/{id} (memberIds/status/timezone), invites (expiry/used). Tách profile private/FCM token khỏi dữ liệu partner được đọc.
3. Backend tạo profile idempotent; callable invite/pair/unpair. Test race hai invite, tự ghép, invite hết hạn, user đã ACTIVE, retries. Khi unpair clear hai user có điều kiện vẫn trỏ đúng coupleId.
4. Pairing UI gọi callable, không client-write activeCoupleId.
5. Chat phân trang/server timestamp/request ID chống trùng; ảnh giới hạn kích thước/MIME, cleanup orphan upload. Không dùng URL tải công khai dài hạn nếu cần thu hồi sau unpair.
6. Chốt đọc lịch sử sau unpair; quản lý cache chat/ảnh giữa các tài khoản trên cùng thiết bị.
7. Streak transaction theo ngày server; test thiếu ngày, tháng/năm mới, duplicate event, đổi timezone thiết bị.
8. Presence MVP dùng hoạt động gần đây; muốn online chính xác dùng RTDB/onDisconnect.
9. NotificationService: permission, token refresh/signout, foreground/background, authorization khi tap deep link.
10. Trước production: đánh giá App Check/Crashlytics, release signing, icon, privacy policy và xóa tài khoản/dữ liệu.

## Git/review

- main là nhánh ổn định; dùng feat/auth, feat/pairing-backend, feat/chat…
- Mỗi PR một luồng nhỏ, đồng đội review, CI xanh trước merge.
- Commit pubspec.lock; không commit build/, .dart_tool/, tokens, service accounts, signing keys, local.properties.
- Firebase client config không phải service-account secret; starter ignore đến khi team thống nhất chính sách repo.
- Người tiếp theo đọc README + FIREBASE.md, chạy kiểm tra, rồi cập nhật file này khi bàn giao.

## Kiểm chứng

- `dart format --output=none --set-exit-if-changed lib test`: đạt, 17 file.
- `flutter analyze`: đạt, không có issue.
- `flutter test`: đạt 6 tests (game, danh sách rỗng, bootstrap retry, auth guard, unpair redirect và game khi auth lỗi).
- `flutter build apk --debug --dart-define=DEMO_MODE=true`: đạt; APK trong build/app/outputs/flutter-apk/app-debug.apk.
- Windows build ban đầu gặp lỗi incremental cache Kotlin trong firebase_core. Đã đặt kotlin.incremental=false trong android/gradle.properties; build lại thành công. Gradle/Java cache vẫn bật.
- Cài APK thành công và mở MainActivity trên emulator-5554 (Android 17/API 37). Có PID ứng dụng và logcat bộ lọc flutter:E/AndroidRuntime:E không có lỗi tại lần kiểm tra. Screenshot: docs/local-home.png.
- iOS/Firebase live chưa kiểm tra trên Windows. GitHub CI chưa chạy vì chưa có remote.
