# Gần nhau — Flutter starter

**Bản local, chưa phải MVP hoàn chỉnh.** Chưa nối Firebase project hoặc GitHub remote.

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
- Màn chính, form Firebase email/password đăng nhập/đăng ký (cần cấu hình thật).
- Vòng quay món ăn có animation, thêm/xóa/lưu danh sách trên thiết bị.
- Truth or Dare 3 cấp độ, bộ thẻ tiệc vui rút/lật thẻ; dữ liệu JSON mẫu.

Chat, camera/gửi ảnh, ghép/hủy cặp, mood/presence, streak và push **chưa triển khai**. Trang chờ hiển thị rõ. Không có online/streak hay đăng nhập giả. Danh sách local không đồng bộ hoặc đảm bảo sao lưu.

## Code và bàn giao

```text
lib/main.dart                         # ProviderScope
lib/app/                              # Bootstrap, router, theme
lib/core/providers/firebase_providers.dart
lib/features/auth/                    # Auth repository, login/register
lib/features/home/                    # Màn chính
lib/features/pairing/                 # Màn giới thiệu, chưa gọi backend
lib/features/games/                   # Data, local persistence, UI/animation
assets/data/                          # JSON game mẫu
docs/FIREBASE.md                      # Cấu hình Android/iOS
docs/HANDOFF.md                       # Trạng thái và phân công hai dev
```

Package/versions trong pubspec.yaml, lockfile được commit. SDK hiện tại dùng `material_ui` theo [migration chính thức](https://pub.dev/packages/material_ui). Chưa thêm camera/local-notifications vì chưa triển khai hai feature đó.

## Kiểm tra

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug --dart-define=DEMO_MODE=true
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`, dùng debug signing để thử nghiệm. iOS cần Mac/Xcode; chưa được xác nhận trên máy Windows này.

Kiểm chứng bàn giao: analyzer sạch, 6 tests đạt, APK debug build/cài/mở thành công trên Android emulator. [Ảnh màn chính chạy thực tế](docs/local-home.png).

## Firebase và GitHub

Theo [docs/FIREBASE.md](docs/FIREBASE.md) trước khi chạy `flutter run --dart-define=DEMO_MODE=false`. firebase_options.dart là placeholder để CLI thay thế, không có credential giả. Firebase lỗi không tự chuyển về demo. Rules khóa các tính năng chưa xây xong.

Hiện chỉ Git local theo lựa chọn của người dùng. Sau khi tạo repo private **rỗng** trên GitHub:

```powershell
git remote add origin https://github.com/YOUR_ACCOUNT/couple_app.git
git push -u origin main
```

Đăng nhập Git Credential Manager khi được yêu cầu, không dán token vào URL/code. Nếu remote đã có commit, fetch và reconcile trước, không force push. GitHub > Settings > Collaborators > mời username đồng đội. Người tiếp theo clone và đọc [docs/HANDOFF.md](docs/HANDOFF.md).

CI format/analyze/test sẵn trong `.github/workflows/flutter.yml`; bắt đầu chạy khi push repo.
