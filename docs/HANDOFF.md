# Bàn giao duolet 0.3.0 — 14/12/2026

## Ảnh Canvas nhẹ hơn, lưu thao tác ngay và gợi ý caption

Ảnh thường mới ghim vào Không gian ảnh có hai bản JPEG. Thumbnail tối đa 48 KiB và cạnh dài 420 px. Bản HD tối đa 480 KiB và cạnh dài 1600 px. Ảnh đơn giản có thể nhỏ hơn nhiều. Canvas dùng thumbnail khi nhìn xa và tiếp tục hiển thị nó trong lúc tải HD khi zoom. Chạm đúp vào ảnh mở chế độ xem HD. Màu chủ đạo lấy từ mẫu ảnh để tô viền và tông khung. Ảnh Canvas cũ dùng file hiện có. Sticker PNG tiếp tục giữ alpha.

Migration `202612200001_pinboard_photo_variants.sql` đã áp dụng trên Supabase. Thumbnail có cùng quyền truy cập theo cặp như ảnh HD. Khi xóa ghim, cả hai file được bỏ tham chiếu rồi xóa qua Storage API. Phiên bản gọi RPC cũ vẫn tương thích. Tọa độ canvas chuẩn hóa theo cạnh 2400, lưu kèm vị trí cũ để đọc dữ liệu trên phiên bản cũ. Firestore legacy ghi thêm tọa độ chuẩn hóa và metadata phiên bản ảnh. Canvas giữ thay đổi kéo/xoay/zoom trong bộ nhớ đến khi snapshot có số revision được xác nhận. Khi lưu thất bại, Canvas trở về dữ liệu máy chủ và báo lỗi.

Android có **Gợi ý theo ảnh** trong hộp caption của Camera và PhotoBooth. ML Kit Image Labeling xử lý ảnh trên máy, đưa ra vài câu tiếng Việt theo cảnh phổ biến. Gợi ý chỉ điền vào ô caption khi người dùng chọn. Bản iOS chưa bật gợi ý vì cần đóng gói resource ML Kit và xác minh bằng Xcode. Mã hóa đầu cuối là hạng mục tùy chọn còn lại. Luồng ảnh bài đăng vẫn dùng quy trình nén trước đó.

## Tạo sticker trong Không gian ảnh

Trên bản cài Android/iOS, mở Không gian ảnh, chọn **Tạo sticker**, chọn ảnh có người và xem bản PNG trong suốt trước khi dùng. Chạm ảnh có sẵn để dán đè hoặc chạm đúp vào chỗ trống. Kéo, thu phóng và xoay sticker bằng thao tác Canvas hiện có. ML Kit Selfie Segmentation phân đoạn người trên thiết bị. Phần tạo sticker hoạt động offline, còn lưu vào Canvas dùng Supabase online cần mạng. Bản web có thể xem và chỉnh sticker đồng bộ.

Migration `202612180001_pinboard_stickers.sql` đã áp dụng trên Supabase. Sticker lưu trong bucket private như ảnh Canvas, được phân lớp lên trên ảnh. RPC cũ vẫn nhận năm tham số và ảnh cũ giữ cách hiển thị cũ. Test PostgreSQL và smoke thật kiểm tra PNG, đọc theo cặp, retry không ghi đè và thu hồi quyền sau khi hủy ghép. Firebase legacy lưu cờ sticker trong tài liệu pinboard. iOS cần kiểm tra build và chạy trên máy có Xcode.

## Web dùng thử qua QR và khoảnh khắc có caption/vị trí — 16/12/2026

Đã xuất bản Flutter web release tại `https://phongdzvclk4.github.io/duolet/` qua GitHub Pages, nhánh `gh-pages`. Link app và `duolet-qr.png` đều trả HTTP 200; trình duyệt đã hiển thị đăng nhập duolet, kiểm tra đăng nhập sai trả đúng thông báo. Mã QR tại `docs/duolet-qr.png` và `D:/CaNhan/duolet-qr.png`; nhóm khoảng 10 người quét QR, đăng ký riêng rồi ghép mã mời. Đây là link public dùng backend/RLS riêng theo từng tài khoản, không phải giới hạn cứng 10 người. Hướng dẫn tại `docs/WEB_TRIAL.md`, cập nhật bằng `scripts/publish-web.ps1`.

Thêm bảng ảnh partner dưới Camera và khi cuộn trang chủ, dựng card theo nhu cầu; lọc đúng người/cặp ACTIVE, thứ tự mới trước. Trả lời giữ `replyToPost`, thả/bỏ cảm xúc ngay trên card, giữ nội dung nếu lỗi. Đưa Hôm nay ăn gì vào ô cũ của Kỷ niệm, mở `/games/food`; Kỷ niệm nằm cuối trang chủ. Camera/PhotoBooth có sửa caption tối đa 500 ký tự và vị trí tùy chọn; người đăng chạm bản đồ OpenStreetMap mở sẵn Việt Nam, đặt tên/đổi/bỏ ghim; người xem mở lại bản đồ từ bài ảnh. Không tự lấy GPS. Bản đồ có attribution, User-Agent, cache của flutter_map và nút thử lại khi lỗi tile.

Migration `202612150004_post_locations.sql` đã chạy trên Supabase thật: thêm JSONB location, RPC kiểm kiểu/tọa độ/tên, giữ transaction upload/couple/streak và UUID idempotency; chữ ký cũ vẫn gọi được qua default argument, base function không được authenticated gọi trực tiếp. Snapshot trả location theo cùng quyền ảnh. Flutter local và Firebase legacy cũng đọc/lưu location; Firebase legacy chưa deploy cloud.

Chuyển phần đọc/ghi/xóa/preview media sang adapter IO/Web: browser dùng Blob/XFile, Android giữ file; uploadBinary hoạt động cho ảnh và video, PhotoBooth dùng adapter đọc/ghép bytes, tải/chia sẻ và phát video dùng đường phù hợp từng nền tảng. Sửa luôn ảnh pinboard Supabase bị đưa vào Image.file. Web build chỉ nhận publishable config, không server key/test password; giữ base `/duolet/`, có màn chờ ban đầu.

Kiểm chứng: analyze không lỗi, 31 tests cũ và 2 widget tests mới đạt (feed reply/react/unpair, sửa caption); test metadata local giữ caption/location sau reaction và JSON reload. PostgreSQL 17 đạt thêm location sai, idempotency không ghi đè vị trí, base RPC không được gọi trực tiếp; live Flutter SDK/cloud smoke đạt đăng/tải ảnh kèm caption/vị trí, partner đọc được, người ngoài và người đã unpair bị chặn. Web release build đạt. Chrome test harness trên máy lỗi bootstrap/treo iframe cả DDC và WASM trước khi chạy bài test; không đánh dấu bài này đạt, đã dừng riêng tiến trình test để cleanup fixture. Bản web release thực đã được mở và kiểm tra login trong trình duyệt. Chưa xác nhận camera/chia sẻ thực trên từng điện thoại hoặc tải đồng thời đủ 10 máy; nhóm dùng thử thực tế là bước kiểm tiếp theo. Không gửi thông tin đăng nhập người dùng vào Git.

## Rà soát và tối ưu ảnh — 15/12/2026

JPEG từ 350 KB được xử lý trong isolate: giữ tỷ lệ/hướng EXIF, cạnh dài tối đa 1600 px, chất lượng 82; chỉ dùng bản nén nếu nhỏ hơn. Không sửa file gốc, giữ preview và UUID thử lại. PNG/WebP giữ nguyên để không mất trong suốt/animation. Ảnh tải về tối đa 2 MB được giữ trong RAM 30 giây để mở lại không gọi mạng; cache phụ thuộc UID/couple nên bị hủy khi đăng xuất/đổi cặp. Không ghi cache ảnh private xuống đĩa. Edge Function bỏ lần gọi Auth thừa: PostgREST vẫn xác thực JWT và RPC vẫn kiểm tra UID/quyền xem mỗi request, không dùng public URL. Đã deploy `media-download` lên project thật.

Kiểm chứng: analyze toàn repo không lỗi; 31 unit/widget tests đạt, live test skip trong suite thường; chạy live Flutter SDK riêng và cloud smoke đều đạt đăng ký/chat/ghép/streak, đăng JPEG lớn, tải bằng tài khoản partner, cache reuse, người ngoài bị từ chối và unpair thu hồi quyền. Ảnh nhiễu thử 4.351.756 → 2.023.330 bytes; upload+publish 1172 ms, partner download 3093 ms trên mạng máy dev, không phải cam kết độ trễ cho mọi mạng. Fixtures đã được dọn theo UID, không dùng tài khoản thật. PostgreSQL 17 backend tests và Firebase JS syntax checks đạt; chưa chạy lại Firebase Emulator hoặc iOS thật lần này. Android debug build Supabase đạt, APK mới tại `D:/CaNhan/duolet-supabase-debug.apk`.

Xóa screenshot cũ không có tham chiếu `docs/local-home.png` và log Firestore local. Rà tham chiếu các Dart files không thấy file nguồn rời; giữ Firebase/local/Supabase vì đều còn entrypoint/test hỗ trợ. Không xóa dữ liệu người dùng, migrations, cấu hình local hoặc credentials. README cập nhật điều hướng và repo GitHub thật. Bao gồm đổi tên duolet và bỏ xác nhận sau phát trượt từ hai yêu cầu trước.

## Phá tàu đổi lượt ngay khi trượt — 15/12/2026

Offline bỏ màn che/xác nhận sau mỗi phát trượt: giữ nguyên hai bàn, đổi người bắn và pháo chỉ lượt ngay. Bắn trúng vẫn giữ lượt. Màn che trong bước giấu tàu và bắt đầu trận giữ nguyên. Cập nhật regression widget/integration theo luồng mới; chỉ chạy test phá tàu và analyze file liên quan, không chạy lại toàn bộ suite hoặc build APK.

## Đổi tên hiển thị duolet — 15/12/2026

Đổi tên trên màn đăng nhập, tiêu đề app, poster, Camera, PhotoBooth, thông báo và nhãn Android/iOS thành duolet. Giữ nguyên ID ứng dụng, URL callback, RPC, bucket và khóa lưu dữ liệu để tương thích backend hiện tại. Không chạy lại test hoặc build theo yêu cầu đổi tên đơn giản của người dùng; APK đã xuất trước đó vẫn mang tên cũ, cần Run/build lại để cập nhật.


## Phá tàu theo ảnh và trúng được bắn tiếp — 15/12/2026

Yêu cầu mới thay luật cũ: trúng tàu giữ lượt, trượt mới đổi lượt ở Offline, Bot và controller Online. Offline chỉ hiện màn che khi giấu tàu/chuyển người sau phát trượt; không che giữa các phát trúng. Bot cũng bắn tiếp khi trúng, dừng khi trượt hoặc thắng. Bắn lại ô đã bắn bị chặn và không đổi lượt. Điều kiện thắng giữ nguyên 17/17 ô của 5 tàu.

Giao diện dùng slate/xanh/cam theo ảnh: 5 hình tàu vector khác nhau (tàu tuần tra, tàu ngầm, tàu nhỏ, khu trục, tàu sân bay) với viền đậm; mỗi bên một màu cyan/đỏ. Editor có Ngẫu nhiên, chọn/giữ kéo/nhấc lại tàu, chạm tàu đã đặt để xoay, nút xoay riêng và Sẵn sàng. Combat fit hai bàn trên một màn hình, bên xanh quay 180 độ cho người ngồi đối diện; thanh số tàu còn sống và score, pháo đánh dấu bên đang bắn, dấu X khi trượt và hiệu ứng vàng khi trúng. Giữ bản đồ 8×8 và hạm đội 2/3/3/4/5 ô đã thống nhất. Chưa thêm lưu ván offline dở hoặc chống gian lận Online phía server.

Kiểm chứng: 29 unit/widget tests đạt (live cloud test skip mặc định), analyze không lỗi. Test ván trọn xác nhận phát trượt chuyển máy, chuỗi 17 phát trúng liên tiếp giữ lượt, bắn lặp bị từ chối, thắng đúng; thao tác kéo/xoay/chồng ô vẫn đạt.

Integration test `integration_test/battleship_offline_test.dart` đã đạt trên Android emulator-5554: hai người xếp ngẫu nhiên đủ 5 tàu, màn che giữa bước giấu, hai bàn đối diện, trúng giữ lượt và trượt chuyển máy. Test chạy độc lập, không gọi Auth hoặc backend, không thay đổi dữ liệu tài khoản. Chế độ Online mới kiểm tra controller/analyze, chưa thử hai thiết bị thật trong lần cập nhật này.

## Nhãn Đăng ảnh và poster vuốt ngang — 15/12/2026

Đổi nhãn “Đăng annrh” thành “Đăng ảnh” tại dashboard, camera, album và kết quả PhotoBooth. Poster đầu trang đổi từ Row ghép/xiên 3 ảnh sang PageView vuốt từng ảnh ngang, có số thứ tự và lớp gradient để chữ đọc rõ; lấy tối đa 20 ảnh gần nhất được phép xem, bỏ video khỏi poster. Ảnh rỗng/loading/error vẫn có UI riêng. Test mới xác nhận vuốt qua lại poster không kéo theo PageView Camera/Trang chủ/Chat.

## Phá tàu 5 chiếc và offline hai người — 15/12/2026

Phá tàu mặc định chế độ Offline 2 người/1 máy, không cần ghép đôi và không gọi repository game trong ván offline. Người 1 giấu trước rồi chuyển máy có màn che, người 2 giấu sau; khi cả hai xong mới bắt đầu bắn. Mỗi phát bắn đổi lượt, kể cả trúng, với màn che và xác nhận người nhận máy. Không cho bắn lại ô đã bắn. Trúng đủ 17 ô của 5 tàu đối thủ là thắng, sau đó mở cả hai bản đồ. Game offline giữ trong state màn hình; thoát game hoặc đổi chế độ sẽ bắt đầu lại, chưa có lưu ván dở. App vẫn dùng luồng đăng nhập chung khi vào ứng dụng.

Hạm đội đúng 2/3/3/4/5 ô: 1 tàu 2 ô, 2 tàu 3 ô, 1 tàu 4 ô, 1 tàu 5 ô. Vẽ nguyên con tàu top-down (thân/mũi tàu, boong, tháp pháo), không tô các khối ô rời. Có danh sách 5 tàu và số đã đặt; long-press kéo từ danh sách hoặc nhấc lại tàu đã đặt, nút xoay ngang/dọc, preview vị trí; không chồng tàu hoặc vượt biên. Khi xoay tại chỗ không đủ chỗ, giữ nguyên tàu và hướng, báo rõ lý do. Có thể chọn tàu rồi chạm ô để đặt thay cho thao tác kéo.

Giữ Bot và Online, áp dụng 5 tàu, chuyển setup host→guest, chỉ đạn thường một ô. Payload fleetVersion=2 và roundId; sau bắn giữ nguyên metadata. Tọa độ serialize theo roster, không sort/ghép tàu kề nhau. validateFleet kiểm đủ 17 ô duy nhất và từng tàu thẳng. Phòng 4 tàu cũ cần tạo ván mới, không chuyển ngầm. Reset online giữ host/guest để tương thích RPC Supabase; bảo mật online vẫn theo giới hạn đã ghi trong SUPABASE.md, chưa phải engine chống gian lận server.

Kiểm chứng: 28 unit/widget tests đạt, live cloud test skip mặc định. Test mới gồm 100 fleet ngẫu nhiên hợp lệ, giới hạn/chồng ô, giữ kéo từ kho tàu và kéo lại tàu trên bản đồ, xoay bị chặn ở biên, metadata sau phát bắn, hai người giấu tàu với màn che, bắn lặp không đổi lượt, chơi trọn ván tới người 1 thắng 17/17. Không thêm package hoặc ảnh mạng.

## Chat, đăng ảnh và kỷ niệm — 15/12/2026

Giữ một MaterialApp.router sau bootstrap, không thay cả cây điều hướng khi snapshot realtime lỗi/loading. Auth UID stream distinct; lỗi đồng bộ tạm thời giữ snapshot cùng UID và hiển thị SnackBar thử lại. SupabaseRepository chủ động refresh session sau RPC ghi để chat/ảnh không phải chờ Realtime. Ảnh dùng uploadBinary, tắt retry ẩn của Storage, có timeout và giữ UUID/object bất biến cho thử lại; query session có timeout để không khóa vòng refresh vô hạn. Camera giữ preview khi lỗi; tải media có giới hạn chờ. Đã kiểm thử Flutter SDK thật trên cloud: gửi 3 tin/phản hồi liên tiếp, publish JPEG và đọc bytes giải mã được, streak và unpair; fixture dọn đúng UID.

Thêm đếm ngày ghép (ngày ghép là ngày 1, UTC+7) dưới chat, tách khỏi streak. Chạm vào bộ đếm xem 10/100/365/1000 ngày và 5/6/7 năm. Năm dùng anniversary lịch thật, 29/2 về 28/2 ở năm không nhuận. Supabase migration `202612150003_relationship_milestones.sql` đã deploy: ghi mốc đến hạn khi tải session, RLS chỉ active couple, receipt riêng từng user/couple/mốc để không báo lặp giữa lần mở app/thiết bị. Popup chúc mừng hiện khi app mở, gom các mốc chưa xem; đây chưa phải push nền khi app đóng. Local có receipt trong snapshot. Firebase legacy chưa triển khai RPC receipt mới, online hiện dùng Supabase.

Kiểm chứng PostgreSQL 17 đạt mốc đến hạn/chưa đến, đủ 7 mốc, idempotency, receipt từng người và RLS người ngoài. 25 unit/widget tests đạt (1 live test skip mặc định), analyze lib/test/integration_test không lỗi. Widget regression gửi liên tiếp giữ trang chat và giữ session khi lỗi realtime đạt; tests lịch UTC+7/leap anniversary/dedup đạt. Mã nguồn chuẩn bị commit trên main; remote GitHub chưa có, cần chủ tài khoản cung cấp URL repo trước khi push. Không đưa config local, fixture password hoặc server credentials vào Git.

## Đăng ký không cần email xác nhận — 15/12/2026

Theo yêu cầu mới nhất của chủ ứng dụng, đã deploy `auth.email.enable_confirmations=false` lên Supabase thật. Public signup trả session ngay, không gửi email; thông tin SMTP trong các mục lịch sử dưới đây không còn là điều kiện đăng ký. Tài khoản người dùng đã tạo trước đó hiện có trạng thái đăng nhập được, không cần bước xác nhận nữa.

Form đăng ký bắt buộc ngày/tháng/năm sinh và lựa chọn giới tính (Nam/Nữ/Khác/Không muốn tiết lộ); date picker dùng tiếng Việt. Local snapshot và Supabase profile lưu `birthday`/`gender`, sửa tên/ngày sinh không làm mất giới tính; hồ sơ cũ thiếu hai trường vẫn đọc được. Migration `202612150001_registration_profile.sql` kiểm tra metadata trong transaction Auth và trả dữ liệu qua session RPC; migration 002 thống nhất constraint ngày sinh với UTC+7. Không đổi membership/streak/RLS. Firebase legacy được cập nhật đọc/lưu fields tương ứng, chưa deploy Firebase cloud.

Đăng nhập sai email hoặc mật khẩu hiển thị đúng “mật khẩu hoặc tài khoản không đúng.” ở local/Supabase/Firebase. Email đăng ký trùng hướng dẫn chuyển sang đăng nhập. Timer chờ 30 giây không còn nhắc thư xác nhận; phản hồi về muộn được nhận nếu vẫn thuộc lượt gửi hiện tại, không cập nhật nhầm trạng thái nút của lượt mới.

Kiểm chứng: public Auth signup cloud đã trả access token ngay và lưu đúng ngày sinh/giới tính; cloud API smoke đạt chat/pair/streak/media/revoke và dọn fixture theo UID. PostgreSQL 17 đạt thêm kiểm tra ngày sinh sai/ngày tương lai/giới tính ngoài allowlist. 22 unit/widget tests đạt, analyze không lỗi. Android debug build đạt. Native regression trên Pixel_6a có lần không đồng bộ streak kịp và kéo theo test tiếp theo còn session; lần chạy lại bị đóng emulator-5556, lần máy ảo ẩn emulator-5580 bị offline giữa bài test. Đã thêm reset session giữa tests, không đánh dấu các lần native này là đạt; kiểm thử UI tích hợp trên máy ổn định vẫn cần chạy lại. Máy ảo ẩn đã dừng, fixtures cloud đều được dọn và không ảnh hưởng tài khoản người dùng.

## Sửa màn đăng ký chờ vô hạn — 15/12/2026

Biểu mẫu đăng nhập/đăng ký kiểm tra đầu vào trước khi gửi, giới hạn chờ 30 giây, luôn mở lại nút trong finally và giữ thông báo tiếng Việt ngay trên màn hình. Timeout đăng ký hướng dẫn kiểm tra email/thư rác hoặc đăng nhập vì request phía server có thể đã thành công; Future.timeout không hủy request gốc. Phản hồi cũ về sau timeout không thay đổi trạng thái nút của lần thử mới. Không đổi backend hoặc tắt xác nhận email.

Kiểm chứng: `dart format lib test` đạt (chỉ format hai file sửa/thêm), `flutter analyze` không lỗi (81.9 giây), `flutter test` đạt 22 tests. Test mới mô phỏng request không phản hồi, hết hạn, thử lại, phản hồi cũ về muộn và lỗi sau retry. Emulator-5554 phân giải/ping Supabase được; endpoint Auth từ máy dev phản hồi HTTP 401 khi không gửi API key. Chưa đủ bằng chứng xác định nguyên nhân request đăng ký thực tế treo; chưa xác nhận việc gửi email đến tài khoản người dùng. SMTP production vẫn là việc còn lại. Phiên debug cũ không attach lại được kịp, đã dừng đúng các tiến trình Flutter của app và chạy lại Supabase trên emulator-5554, không xóa dữ liệu app. Android debug build đạt (Gradle 51.1 giây, cài 6.9 giây); Supabase init thành công. Hot reload không thay đổi mã đạt 302 ms (compile 49 ms, reassemble 112 ms). Đây chưa phải benchmark reload khi sửa nhiều thư viện và chưa xác nhận đăng ký email thật end-to-end.

## Cập nhật Supabase online — 14/12/2026

Theo yêu cầu mới, backend online chính chuyển sang Supabase. Đã tạo organization annrh (`bovymannizaalufnmejs`) và project annrh (`mnyfegldjszwztqawgkn`, Singapore), triển khai 3 migrations, private bucket, RLS, Realtime publication và Edge Function `media-download`. CLI đã link project; dry-run báo remote up to date. Firebase và local vẫn giữ như các chế độ riêng; lịch sử trạng thái Firebase ở dưới không mô tả backend online mới.

Flutter dùng `backend_providers.dart` để khởi tạo theo DEMO_MODE/BACKEND; SupabaseRepository nối vào session controller hiện tại. Các tính năng đã nối: đăng nhập/đăng ký xác nhận email, profile, ghép mã/hủy cặp/ghép người lạ opt-in, chat UUID idempotent, phản ứng/reply, đăng ảnh/video, streak transaction UTC+7, pinboard và phòng chơi revision. Giữ các thay đổi game/PhotoBooth hiện có. Thêm share sheet ảnh/video trong chi tiết bài đăng và bộ phát video; không tự động đăng vào Locket.

Đặc biệt: kiểm thử thật phát hiện CDN của authenticated Storage có thể giữ quyền của JWT sau unpair. Migration 003 hạn chế direct GET còn chủ file; partner tải qua Edge Function xác minh JWT + membership mỗi request và trả no-store. Cloud test đã xác nhận cùng JWT vừa tải được sẽ bị 403 sau unpair. Không thể thu hồi file người dùng đã lưu ra thiết bị.

Kiểm chứng: PostgreSQL 17 embedded đạt 9 nhóm checks (migrations, race pair/1-1, idempotency, streak UTC+7/liên tục/reset, RLS/media image+video/reply/reaction, pinboard/game revisions, revoke và match/cancel); cloud API smoke đã đạt và tự dọn đúng UID test; `integration_test/supabase_flow_test.dart` đã đạt trên Android 17 emulator với backend thật (26 giây sau build). `flutter analyze` không lỗi; 21 unit/widget tests đạt. Sửa test PhotoBooth đang treo vì file I/O trong fake async, cuộn tới category Love và chờ frame hữu hạn; không bỏ luồng kiểm thử. Sửa native FileProvider static call để Android biên dịch được.

Chạy: chọn **Supabase online** trong Android Studio hoặc `flutter run --dart-define-from-file=config/supabase.local.json`. File config local chỉ có URL + public key, bị gitignore; máy khác dùng file example. DB password và server test credential lưu DPAPI ngoài repo, không đưa vào Flutter/GitHub/ZIP. Fixture Android được tạo riêng, xóa config và user sau test; không có tài khoản test cố định trên cloud.

Xem [SUPABASE.md](SUPABASE.md) cho deploy và quy trình kiểm thử. Push FCM/APNs nền, SMTP production, quota/orphan cleanup, xóa tài khoản, phân trang và iOS thật vẫn còn. Game server hiện kiểm membership/revision/payload, chưa xác thực luật từng lượt/chống gian lận Battleship. Các RPC SECURITY DEFINER được cấp authenticated là chủ đích và có kiểm UID, không mở ghi bảng để xử lý cảnh báo Advisor.

## Kết quả hiện tại

UI theo ảnh người dùng: PageView trái camera nền đen, giữa dashboard pastel, phải là Ghép đôi và bắt đầu chat (hiển thị chat trực tiếp khi đã ghép đôi); Hồ sơ mở khi bấm avatar chữ cái ở góc trên bên phải dashboard. Bốn chức năng chính Đăng annrh/PhotoBooth/Không gian ảnh/Kỷ niệm cùng ô Trò chơi (gồm 3 trò: Chọn món đi date gói Sinh viên/Cao cấp + tự chọn món + quay/rút thẻ, Thật hay Thách chế độ Tìm hiểu nhau/Drink King, Hiểu ý nhau chơi 2 người trên 1 máy). PhotoBooth chuyển sang trang chọn kiểu khung (1×4, 2×2, 2×3, 2×4) và frame trang trí (Cute/Teen/Basic/Love), hỗ trợ chụp camera hoặc chọn từ thư viện, rồi xem trước, đăng annrh, tải về máy (MediaStore/Pictures/annrh trên Android) hoặc chia sẻ qua ứng dụng khác (FileProvider + Intent.ACTION_SEND). Đã gỡ route và source mini-game/màn cũ không dùng; lịch sử Git vẫn giữ phiên bản trước.

Đăng nhập bắt buộc cả local/Firebase. Local có tài khoản mẫu và đăng ký mới (PBKDF2 salt), migrate snapshot v1 sang v2 giữ nội dung và yêu cầu đăng nhập lại. Có lịch, cây ảnh, gallery picker, PhotoBooth thật 4 khung, cảm xúc/trả lời ảnh, ghép mã/system match và streak.

Backend Functions + Admin, Firestore/Storage rules, query client và Auth/Storage/Firebase modes đã được viết. Cloud Functions không tin UID/ngày/streak của client. FCM FID đăng ký thiết bị và notifyMessage có code, chưa test push online. Xem BACKEND.md cho contracts và giới hạn.

## Trạng thái cloud

CLI đã đăng nhập dưới tài khoản người dùng. Google Cloud project `annrh-couple-20261214` đã tạo; addFirebase vẫn lỗi 403 PERMISSION_DENIED. Firebase activation, database/bucket, billing và deploy chưa hoàn tất. Không chép credentials CLI vào repo. firebase_options.dart thật còn placeholder. Emulator project demo-annrh tách riêng, không dùng dữ liệu cloud.

## Kiểm chứng

- 18 unit/widget tests đạt (cập nhật 14/12/2026): bắt login, dashboard/profile qua avatar/logout, vuốt phải ghép đôi/chat trực tiếp, lịch/cây rỗng, chat guard, quyền post/reply/reaction, account salted hash, v1 migration, pair/streak/rollback/disk reload, 3 trò chơi cặp đôi (chọn món, thật hay thách, hiểu ý nhau), và PhotoBooth khung 1×4/2×2/2×3/2×4 + chọn frame + tải về/chia sẻ. Chưa chạy lại native integration test trên emulator Android thật cho channel MediaStore/FileProvider.
- Cập nhật 14/12/2026: sửa test widget trò chơi để cuộn tới card “Thật hay Thách” trước khi tương tác và sửa route/cây ảnh dùng đợi giới hạn thay vì `pumpAndSettle`; [test/games_test.dart](../test/games_test.dart) và [test/app_test.dart](../test/app_test.dart) đã pass riêng, với 3 test/2 test tương ứng.
- Backend Emulator rules/service test đã đạt: race pair, 1-1, idempotent send, streak UTC+7, membership/Storage/revoke. Chạy lại sau chỉnh sửa cuối trước commit.
- Android Firebase end-to-end và camera integration đang xác nhận bản cuối; cập nhật kết quả trước bàn giao.
- iOS/push thật/cloud deploy/GitHub CI chưa kiểm tra.

## Người tiếp theo

Dev A sở hữu Flutter presentation/camera/calendar/tree; Dev B sở hữu functions/rules/contracts. Hai người thống nhất schema và auth/session adapter trước thay đổi. Đọc README, LOCAL_TEST, BACKEND và FIREBASE.

Ưu tiên: hoàn tất quyền Firebase activation, xác nhận chi phí/billing với chủ tài khoản, cấu hình FlutterFire/APNs, chạy tests, rồi deploy. Sau đó App Check/rate limits, orphan cleanup, phân trang, tài khoản/xóa dữ liệu, offline và iPhone thật. Không coi app local hoặc Emulator là production đã triển khai.

GitHub chưa có remote. CI đã có Flutter và backend rules tests, các native integration chạy riêng trên emulator/device. Giữ lockfiles, không commit build/node_modules/credentials. Các APK debug chỉ để thử.
