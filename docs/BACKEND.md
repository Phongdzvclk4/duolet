# Backend annrh

Node.js 22, Firebase Admin 14.6, Functions 7.4. Region asia-southeast1. Tất cả callable yêu cầu Firebase Auth; không nhận UID actor từ client. Chưa bật App Check bắt buộc vì project online chưa sẵn sàng.

## Schema

| Đường dẫn | Dữ liệu / quyền |
| --- | --- |
| users/{uid} | name, birthday, activeCoupleId; server-write, đọc chính mình hoặc người đang ghép |
| users/{uid}/devices/{id} | fid, platform, updatedAt; chỉ owner ghi/đọc, trigger Admin đọc để gửi FCM |
| invites/{code} | ownerId, expiresAt, used, coupleId; không client read/write |
| matchQueue/{uid} | expiresAt 5 phút; chỉ callable thao tác |
| couples/{id} | memberIds[2], ACTIVE/ENDED, partner/blind, createdAt, streakCount, lastCompleteDay |
| couples/{id}/messages/{sender_requestId} | text, senderId, createdAt, replyToPost; callable-write, member ACTIVE đọc |
| couples/{id}/days/{YYYY-MM-DD} | memberIds tương tác, complete; server-only write |
| posts/{owner_requestId} | ownerId, coupleId nullable, storagePath, caption, reactions, createdAt, dayKey |
| Storage uploads/{uid}/{requestId}/image.jpg | create-only bởi owner, MIME ảnh và <=15MB; đọc owner hoặc member cặp ACTIVE theo metadata post |

Không dùng getDownloadURL công khai dài hạn: Flutter tải bytes qua Storage SDK/rules. Người tạo vẫn xem bài của mình sau unpair; partner bị thu hồi quyền. Chat cũ không đọc lại trong MVP này. Client posts query own ownerId và partner ownerId + coupleId, không query mọi users/posts.

## Callable

| Tên | Input | Hành vi |
| --- | --- | --- |
| ensureProfile | name tùy chọn | Tạo hồ sơ idempotent sau Auth |
| updateProfile | name, birthday | Chỉ cập nhật hồ sơ chính mình |
| createInvite | {} | Mã 6 số có hạn 24h; từ chối nếu ACTIVE |
| acceptInvite | code | Transaction đọc invite + hai users, tạo cặp và cập nhật cả hai nguyên tử |
| unpair | {} | Transaction kết thúc cặp và clear cả hai, retry khi đã độc thân trả ok |
| findMatch / cancelMatch | {} | Tự nguyện vào/rời queue; transaction bảo đảm một ACTIVE |
| sendMessage | requestId, content, replyToPost? | Kiểm tra member và bài gốc; idempotent theo sender/requestId |
| publishPost | requestId, expectedCoupleId, caption? | Kiểm tra file đã upload và membership không đổi; idempotent theo owner/requestId |
| reactPost | postId, emoji hoặc null | Chỉ ảnh của partner ACTIVE, một cảm xúc mỗi user |

Mã mời cloud chưa có cơ chế hủy riêng; các mã chưa dùng của cùng owner đều hết hiệu lực thực tế khi owner đã ACTIVE, và tự hết hạn 24h. Local tạo mã mới thay mã cũ. Không quảng bá mã ghép là bí mật xác thực; phải đăng nhập và xác nhận ghép.

Streak chỉ tính text/image publish hợp lệ. Transaction đọc daily set và couple aggregate trước khi ghi. Đủ hai người mới tăng một lần, lastCompleteDay phải là hôm trước để nối chuỗi; nếu thiếu ngày thì bắt đầu lại 1. UI hiển thị 0 khi lastCompleteDay quá hôm qua dù chưa có thao tác mới. Ngày server cố định Asia/Ho_Chi_Minh, client không gửi ngày hoặc count. Cảm xúc và mở app không tính streak.

Trigger notifyMessage dùng FID API của Firebase Messaging 17/Admin14, notification generic và tag/collapse ID ổn định; tắt trong Emulator. Client có nút bật thông báo, unlink device trước logout, foreground SnackBar và tap mở danh sách chat. Push thật/APNs/iOS chưa được kiểm tra. Backend retry có thể giao thông báo ít nhất một lần.

## Kiểm chứng và môi trường

```powershell
npm ci --prefix functions
.\scripts\firebase-local.ps1 -Mode rules
.\scripts\firebase-local.ps1 -Mode app
```

Rules test chạy dưới demo-annrh, không chạm project online. Kiểm tra race ghép cặp, tự ghép, duplicate send/streak, quyền người ngoài, MIME Storage và thu hồi sau unpair. App integration test chạy Android/Auth/callable/Firestore/Storage. Các script chỉ bind Emulator localhost; không mở dịch vụ ra Internet.

## Project online và deploy

Google Cloud project annrh-couple-20261214 đã được tạo, addFirebase trả 403 PERMISSION_DENIED. Cần chủ tài khoản mở Firebase Console, chọn project này và hoàn tất activation/điều khoản/quyền. Không tạo project khác liên tiếp để né lỗi. Chưa tạo database/bucket, chưa bật billing hoặc deploy.

Sau khi project được kích hoạt: bật Email/Password, tạo Firestore region phù hợp, liên kết Blaze khi chủ tài khoản chấp thuận để dùng Storage/Functions, tạo bucket, chạy FlutterFire configure để thay firebase_options.dart. Deploy rules trước khi mở app thật. Chạy tests rồi deploy:

```powershell
firebase deploy --project annrh-couple-20261214 --only firestore,storage,functions
```

Lệnh chỉ là hướng dẫn; chưa được thực thi trên cloud. Không deploy trước khi setup Auth/database/bucket/billing và kiểm tra cấu hình. Không commit service-account, APNs, tokens hoặc credentials CLI.

## Giới hạn cần xử lý trước phát hành

- Bổ sung App Check/rate limits/quotas và abuse moderation, email verification và xóa tài khoản/dữ liệu.
- Có giới hạn 200 tin gần nhất trên client, chưa có tải trang lịch sử cũ. Posts chưa phân trang.
- Retain upload nếu callable timeout không rõ kết quả; cần scheduled cleanup orphan file sau thời gian an toàn trước production.
- Snapshot cache được xóa khi sign out; cần test chuyển tài khoản/offline trên máy thật và chính sách lưu ảnh lâu dài.
- Push thật, iOS, background picker lost-data recovery, xuất/chia sẻ cây ảnh chưa kiểm chứng/triển khai đầy đủ.
- Không backup Emulator mặc định; local snapshot không tự migrate lên Firebase.

Nguồn: https://firebase.google.com/docs/functions/get-started, https://firebase.google.com/docs/rules/unit-tests, https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024.
