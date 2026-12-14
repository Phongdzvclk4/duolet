# Bàn giao — 14/12/2026 — v0.2.0

## Hiện trạng

**Bản thử toàn luồng local trên một thiết bị**, chưa phải MVP cloud. Người dùng đã yêu cầu mô phỏng nhiều người để thử trước Firebase. Chưa có Firebase project hoặc GitHub remote.

Đã làm:

- Flutter Android/iOS, Riverpod/GoRouter; local và Firebase mode tách rõ, Firebase lỗi không tự fallback.
- Ba hồ sơ An/Bình/Chi, đổi vai ngay trong app; các màn local có nhãn ngày mô phỏng UTC+7.
- Mã mời dùng một lần/hạn 24 giờ, chống tự ghép và ghép thêm khi đang ACTIVE; hủy cặp trả hai người về độc thân. Cặp mới tách lịch sử và streak.
- Chat text, ảnh chung hai phía, trạng thái rỗng/lỗi/đang lưu. Đổi người/cặp xóa draft và guard trang riêng tư.
- Camera thật bằng camera ^0.12.2, enableAudio=false; init/dispose/capture được xếp hàng theo lifecycle; preview/chụp lại/xác nhận gửi, từ chối quyền có hướng dẫn/thử lại. Chưa nối Firebase upload.
- Album và ảnh trong chat. File ảnh lưu Application Support, filename tương đối trong JSON. Ảnh gửi thất bại được cleanup, không sửa snapshot trước khi lưu thành công.
- Streak tính từ sự kiện gửi tin/ảnh theo ngày UTC+7, cả hai đủ mới tăng một lần, ngày thiếu đã kết thúc reset. Đồng hồ mô phỏng tiến ngày chung, không sửa giờ OS.
- Session file ghi .next rồi rename; một writer, chặn bấm trùng, rollback state khi ghi lỗi. Dữ liệu hỏng báo lỗi thay vì tự reset.
- Mini-game như v0.1; danh sách món ăn hiện dùng chung trong mô phỏng.
- AuthRepository/form Firebase email-password giữ nguyên; rules khóa feature cloud chưa hoàn tất; CI format/analyze/unit/widget tests.

## Kiểm chứng phiên bản này

- Analyzer sạch; 15 unit/widget tests đạt: game, bootstrap retry, Firebase route guards, local UI pair/chat/đổi vai/Chi bị chặn, invite/self/expiry/consumption/1-1, UTC+7 midnight/streak reset, history isolation, rollback/orphan image cleanup, stale camera context, double send, disk overwrite/reload và corrupted snapshot.
- Android debug APK đã build và cài cập nhật thành công. Giữ kotlin.incremental=false để tránh lỗi Kotlin cache giữa workspace ổ D và Pub cache ổ C trên Windows.
- Native integration test đạt trên emulator-5554 (Android 17/API 37): UI ghép An/Bình, đổi vai, gửi tin, chụp/gửi ảnh thật, đọc lại file session và streak=1. Dữ liệu test dùng thư mục riêng rồi dọn, không sửa session demo.
- Đã build/cài/mở lại APK entrypoint lib/main.dart sau integration test; screenshot docs/local-home.png được cập nhật, logcat flutter:E/AndroidRuntime:E không có lỗi tại lần kiểm tra.
- iOS chưa build/test trên Windows; cần Mac/Xcode + iPhone thật. Firebase live và GitHub CI chưa chạy.

## Cách thử và tiếp tục

- README.md: chạy project và GitHub sau này.
- LOCAL_TEST.md: kịch bản ghép An/Bình, chat, camera, streak qua ngày và hủy/ghép Chi; lệnh integration test.
- FIREBASE.md: cấu hình native, security/rules/transaction/timezone trước khi nối cloud.

## Phân công hai dev

| Thời gian | Dev A — Flutter | Dev B — Firebase/backend |
| --- | --- | --- |
| Tuần 1 | Thử local trên máy thật, profile, bổ sung UX | Chốt schema, Firebase dev, profile/rules/emulator tests |
| Tuần 2 | Pair UI + chat phân trang kết nối repository thật | Invite/pair/unpair callable transactions, rule tests |
| Tuần 3 | Camera/upload retry/gallery thật | Storage validation/cleanup, streak idempotent, FCM |
| Tuần 4 | Tích hợp, offline, quyền, thiết bị thật | Test race/reset ngày/unpair, vận hành và quotas |

## Việc còn lại trước cloud MVP

1. Chọn Firebase dev project và GitHub private repo; chốt app/bundle IDs trước đăng ký.
2. Chốt schema users/couples/invites/messages/moments; tách profile riêng và FCM token khỏi dữ liệu partner đọc được.
3. Viết backend tạo profile, invite/pair/unpair transactions + retry idempotency. Không port quyền đổi vai, đồng hồ mô phỏng hay tin tưởng snapshot local sang production.
4. Tạo repository thật cho UI, chat phân trang/stream, upload với MIME/kích thước/cleanup. FileLocalStore hiện là backend mô phỏng; chưa có sync/migration dữ liệu demo lên Firebase.
5. Port đặc tả streak sang backend, dùng server clock Asia/Ho_Chi_Minh. Rule chống client tự tăng streak/membership; test cạnh tranh và duplicate events.
6. Chốt chính sách lịch sử/cache/xóa dữ liệu sau unpair. Local hiện giữ lịch sử cũ trên disk nhưng ẩn trong giao diện; không coi đây là bảo mật dữ liệu thật.
7. Mood/presence (hoạt động gần đây hoặc RTDB/onDisconnect), NotificationService/token lifecycle/deep links; App Check/Crashlytics nếu cần.
8. iOS permissions/lifecycle/ảnh thật trên Mac+iPhone; release signing/icon/privacy policy/xóa tài khoản trước phát hành.
9. Local prototype chưa giới hạn/phân trang chat lớn, chưa backup hoặc encryption; gỡ app mất dữ liệu.

## Git và review

main là nhánh ổn định. Dùng feature branches, PR nhỏ, đồng đội review/CI trước merge. Dev A sở hữu presentation; Dev B functions/rules/backend contracts. Thống nhất models/repository trước khi cùng sửa.

Commit pubspec.lock; không commit build/.dart_tool/tokens/service-account/APNs/signing/local.properties. GitHub Actions kiểm tra format/analyze/tests; native camera integration cần thiết bị riêng. Cập nhật file này mỗi lần bàn giao.
