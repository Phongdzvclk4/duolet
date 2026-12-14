# Gần nhau — bản thử toàn luồng local

**Phiên bản 0.2.0: thử ghép cặp, chat, ảnh và streak trên một thiết bị.** Chưa nối Firebase project hoặc GitHub remote.

## Chạy ngay

Flutter **3.50.1**, Dart **3.14**, Android Studio có plugin Flutter/Dart và Android emulator.

```powershell
cd D:\CaNhan\couple_app
flutter pub get
flutter run --dart-define=DEMO_MODE=true
```

Android Studio > Open > chọn thư mục này > chọn **Local demo**, thiết bị, Run. Nếu cấu hình chưa hiện: tạo Flutter Run Configuration, entrypoint `lib/main.dart`, additional arguments `--dart-define=DEMO_MODE=true`. Default cũng là local nên Run thông thường hoạt động.

## Đã có

- main.dart, app.dart, app_router.dart, firebase_providers.dart dùng Riverpod/GoRouter.
- Bootstrap loading/error/retry, router giữ instance khi auth đổi, guard auth/couple.
- Ba hồ sơ local An/Bình/Chi, đổi vai từ góc trên để thử hai phía và ràng buộc 1-1.
- Tạo/chấp nhận mã mời 24 giờ, ghép/hủy cặp, tách lịch sử từng cặp.
- Chat và ảnh giữ khi đóng mở app. Camera thật, đổi camera, xem trước, chụp lại và gửi.
- Streak theo ngày UTC+7: cả hai gửi ảnh/tin nhắn mới tăng; bỏ ngày thiếu tương tác thì reset. Có nút tiến ngày mô phỏng.
- Form Firebase email/password đăng nhập/đăng ký (cần cấu hình thật).
- Vòng quay món ăn có animation, thêm/xóa/lưu danh sách trên thiết bị.
- Truth or Dare 3 cấp độ, bộ thẻ tiệc vui rút/lật thẻ; dữ liệu JSON mẫu.

Đọc [kịch bản chạy thử](docs/LOCAL_TEST.md) để thử toàn bộ luồng. Đây là mô phỏng nhiều hồ sơ trên cùng máy, không phải đồng bộ hai điện thoại hoặc auth thật. Mood/presence và push chưa triển khai. Cần backend/repository Firebase cho ghép cặp/chat/ảnh/streak; DEMO_MODE=false không tự bật các luồng local này trên cloud.

## Code và bàn giao

```text
lib/main.dart                         # ProviderScope
lib/app/                              # Bootstrap, router, theme
lib/core/providers/firebase_providers.dart
lib/features/auth/                    # Auth repository, login/register
lib/features/home/                    # Màn chính
lib/features/local/                   # Session, file store, controller, đồng hồ
lib/features/pairing/                 # Pair/unpair local, Firebase chưa nối
lib/features/chat/                    # Chat local
lib/features/moments/                 # Camera thật, ảnh local, album
lib/features/streak/                  # Streak theo ngày UTC+7
lib/features/games/                   # Data, local persistence, UI/animation
assets/data/                          # JSON game mẫu
docs/FIREBASE.md                      # Cấu hình Android/iOS
docs/HANDOFF.md                       # Trạng thái và phân công hai dev
```

Package/versions trong pubspec.yaml, lockfile được commit. SDK hiện tại dùng `material_ui` theo [migration chính thức](https://pub.dev/packages/material_ui). Đã thêm camera ^0.12.2, path_provider ^2.1.6 và integration_test (Flutter SDK). Camera chỉ chụp ảnh, không xin quyền micro.

## Kiểm tra

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter build apk --debug --dart-define=DEMO_MODE=true
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`, dùng debug signing để thử nghiệm. iOS cần Mac/Xcode; chưa được xác nhận trên máy Windows này.

Kết quả kiểm chứng hiện tại trong [HANDOFF.md](docs/HANDOFF.md). Camera integration test cần emulator/device được cấp quyền camera; xem LOCAL_TEST.md. [Ảnh màn chính](docs/local-home.png).

## Firebase và GitHub

Theo [docs/FIREBASE.md](docs/FIREBASE.md) trước khi chạy `flutter run --dart-define=DEMO_MODE=false`. firebase_options.dart là placeholder để CLI thay thế, không có credential giả. Firebase lỗi không tự chuyển về demo. Rules khóa các tính năng chưa xây xong.

Hiện chỉ Git local theo lựa chọn của người dùng. Sau khi tạo repo private **rỗng** trên GitHub:

```powershell
git remote add origin https://github.com/YOUR_ACCOUNT/couple_app.git
git push -u origin main
```

Đăng nhập Git Credential Manager khi được yêu cầu, không dán token vào URL/code. Nếu remote đã có commit, fetch và reconcile trước, không force push. GitHub > Settings > Collaborators > mời username đồng đội. Người tiếp theo clone và đọc [docs/HANDOFF.md](docs/HANDOFF.md).

CI format/analyze/test sẵn trong `.github/workflows/flutter.yml`; bắt đầu chạy khi push repo.
