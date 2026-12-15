# Supabase — annrh

Project thật: [annrh](https://supabase.com/dashboard/project/mnyfegldjszwztqawgkn), ref `mnyfegldjszwztqawgkn`, Singapore (`ap-southeast-1`). Đã tạo trong organization annrh của chủ tài khoản. Firebase cũ vẫn giữ để bàn giao; các chế độ không dùng chung tài khoản hoặc tự chuyển dữ liệu.

## Chạy Android Studio / Flutter

Chọn run configuration **Supabase online**, hoặc:

```powershell
flutter pub get
flutter run --dart-define-from-file=config/supabase.local.json
```

`config/supabase.local.json` đã được tạo trên máy này, chỉ chứa URL và public client key. Máy khác copy `config/supabase.example.json` sang tên trên và điền Project Settings → API Keys → publishable/anon key. **Không dùng service_role / sb_secret trong Flutter.** File local bị gitignore. App vẫn mặc định local nếu không truyền define; Firebase Emulator giữ flag cũ hoặc `BACKEND=firebase`.

Theo yêu cầu ngày 15/12/2026, xác nhận email đã tắt trên cloud (`auth.email.enable_confirmations=false`). Nhập tên, ngày/tháng/năm sinh, giới tính, email và mật khẩu; đăng ký xong có session và vào app ngay. Giới tính gồm Nam/Nữ/Khác/Không muốn tiết lộ. Ngày sinh và giá trị giới tính được kiểm tra ở client và trigger database, lưu vào profile; hồ sơ cũ chưa điền vẫn đọc được. Điện thoại cần Internet; không cần bật server trên máy tính.

Đăng ký không gửi thư và không cần SMTP. Callback Android/iOS vẫn giữ để dùng cho các luồng Auth khác sau này. SMTP chỉ cần khi bổ sung chức năng gửi thư như quên mật khẩu hoặc bật lại xác nhận email. Đăng nhập sai tài khoản/mật khẩu hiển thị đúng: “mật khẩu hoặc tài khoản không đúng.”

## Backend và dữ liệu

- Auth email/password; trigger tạo profile, không lưu mật khẩu trong bảng public. Email chỉ trả về cho chính người dùng.
- `active_links.user_id` primary key đảm bảo tối đa một cặp ACTIVE. RPC ghép/hủy khóa UID theo thứ tự, kiểm tra lại trạng thái; mã 6 số hết hạn sau 24 giờ và chỉ dùng một lần. Không ghi membership trực tiếp từ client.
- Hàng đợi người lạ chỉ gồm người chủ động tham gia, TTL 5 phút. Ghép xong trở thành kết nối ACTIVE duy nhất, cùng cơ chế chat và hủy cặp.
- Chat UUID chống gửi trùng khi retry, reply chỉ tới bài của người đang ghép. Realtime làm tín hiệu tải lại snapshot; thêm refresh 15 giây để bù reconnect/delete và đổi ngày. Snapshot hiện giới hạn 200 tin gần nhất, 500 bài gần nhất; chưa có tải trang lịch sử cũ.
- Streak được cập nhật trong transaction cùng tin nhắn/bài đăng, khóa dòng couple; cả hai phải tương tác cùng ngày mới tăng một lần. Ngày lấy từ server `Asia/Ho_Chi_Minh` (UTC+7), bỏ ngày sẽ về 0 hiệu lực và lần hoàn thành tiếp theo bắt đầu lại từ 1. Đồng hồ client không quyết định dữ liệu lưu.
- Private bucket `annrh-media`: ảnh JPG/PNG/WebP ≤15 MB, video MP4/MOV ≤50 MB. Server kiểm metadata Storage; đây chưa phải pipeline quét nội dung/transcode. Không dùng public URL hoặc signed URL cho người ghép.
- **Tải media qua Edge Function `media-download`**: xác minh Auth, kiểm lại membership qua RPC, stream bytes với no-store. Direct Storage GET chỉ dành cho chủ file; người ghép không có quyền tải trực tiếp. Cách này tránh CDN lưu quyền của JWT người cũ. File đã được người xem tải/lưu/chụp màn hình không thể thu hồi từ thiết bị của họ.
- Pinboard lưu tọa độ/scale/rotation và revision; người ghép có thể sắp xếp, chủ ảnh mới được xóa. Phòng chơi có membership, kiểm payload và optimistic revision; luật từng nước đi vẫn ở client. Battleship hiện chia sẻ payload, chưa phù hợp chơi cạnh tranh chống gian lận.
- Các RPC `SECURITY DEFINER` cố ý được cấp authenticated vì client không có quyền ghi bảng trực tiếp. Tất cả đều đặt search_path rỗng, lấy UID từ Auth và kiểm quyền. Advisor sẽ cảnh báo các entrypoint này; không đổi thành invoker hoặc mở quyền bảng để làm mất cảnh báo.

## Deploy thay đổi

```powershell
npx supabase login
npx supabase db push --remote=mnyfegldjszwztqawgkn --dry-run
npx supabase db push --remote=mnyfegldjszwztqawgkn --yes
npx supabase config diff --remote=mnyfegldjszwztqawgkn
npx supabase config push --remote=mnyfegldjszwztqawgkn --yes
npx supabase functions deploy media-download --remote=mnyfegldjszwztqawgkn --use-api --yes
```

`verify_jwt=false` ở gateway tránh lệ thuộc cơ chế JWT legacy của nền tảng; handler tự xác minh JWT bằng Auth API trước mọi kiểm tra/download. Không bỏ bước này. Function dùng secret tự có của môi trường Supabase, không cần gửi key qua chat.

DB password đã sinh ngẫu nhiên và lưu DPAPI ngoài repo tại `%USERPROFILE%/.codex/secrets/annrh/supabase-db.dpapi`, chỉ tài khoản Windows hiện tại giải mã được. Có thể reset trong Supabase Dashboard khi bàn giao; không đưa vào ZIP/GitHub. Không cần password này để chạy app.

## Kiểm thử

```powershell
npm ci --prefix supabase/tests
node supabase/tests/backend.test.mjs
flutter analyze
flutter test
```

PostgreSQL 17 embedded thật kiểm migrations, tranh chấp mã ghép, idempotency, streak liên tục/reset/UTC+7, RLS, ảnh/video, reaction/reply, pinboard/game revision và hủy quyền. Schema Auth/Storage trong bài test được dựng tối thiểu; cloud smoke riêng kiểm API Supabase thật.

`supabase/tests/cloud-smoke.mjs` cần `ANNRH_TEST_SERVICE_KEY` chỉ ở tiến trình test trên máy dev. Đăng ký qua public Auth API để kiểm tra session được cấp ngay, kiểm ngày sinh/giới tính, rồi gọi API với JWT người dùng, rồi dọn objects/rows/users đúng UID vừa tạo; không dùng tài khoản người dùng thật. `--android` tạo fixture ngắn hạn và chạy `integration_test/supabase_flow_test.dart` trên `emulator-5554`. Không gửi key server vào dart-define. Fixture password bị xóa sau test, tài khoản bị xóa khi cleanup.

## Locket và việc còn lại

Trong chi tiết bài đăng có **Chia sẻ ảnh/video…**, mở share sheet Android/iOS. Locket có xuất hiện/nhận định dạng đó hay không tùy phiên bản app trên máy. Nếu không, lưu qua ứng dụng ảnh/tệp rồi chọn thủ công trong Locket. Chưa có API công khai chính thức được xác nhận để tự đăng ảnh/video vào tài khoản Locket; không yêu cầu mật khẩu hay lấy token Locket. [Locket Gold](https://help.locket.com/en/articles/11057185-what-is-locket-gold-and-what-features-are-included) có tính năng upload ảnh từ Camera Roll; không suy ra mọi video từ app khác đều nhập được.

FCM/APNs push nền chưa nối sang Supabase: nút thông báo trả hướng dẫn thay vì gọi Firebase sai chế độ. Cần credentials push của chủ ứng dụng và kiểm thử máy thật để hoàn tất. Trước phát hành rộng còn cần giới hạn quota toàn tài khoản, cleanup upload mồ côi qua Storage API (không xóa riêng storage.objects), phân trang, xóa tài khoản/dữ liệu và iPhone thật. Không coi các hạng mục này đã hoàn thành chỉ vì backend MVP đã deploy.

Tham khảo: [Supabase Flutter](https://supabase.com/docs/guides/getting-started/quickstarts/flutter), [Storage permissions](https://supabase.com/docs/guides/storage/security/access-control), [Private CDN và thu hồi quyền](https://supabase.com/docs/guides/storage/cdn/smart-cdn).
