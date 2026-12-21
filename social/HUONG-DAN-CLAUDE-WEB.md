# Hướng dẫn cho Claude (trình duyệt): tạo fanpage "Cửu Chương Vui" và bật tự đăng mẹo mỗi ngày

Bạn đang làm giúp anh Gia (chủ app Cửu Chương Vui) trong trình duyệt của anh ấy. Mục tiêu:

1. Tạo fanpage Facebook **Cửu Chương Vui** và điền đầy đủ thông tin.
2. Tạo app Meta và lấy **mã truy cập fanpage** có quyền đăng bài.
3. Lưu `FB_PAGE_ID` và `FB_PAGE_TOKEN` vào GitHub Secrets của repo `hoanggia87/BangCuuChuong`.
4. Chạy thử để fanpage đăng **Mẹo nhớ #1**. Từ hôm sau, GitHub Actions tự đăng một mẹo lúc 20:00 giờ Việt Nam.

Giao diện Facebook và Meta for Developers thay đổi thường xuyên. Tên nút có thể khác một chút; hãy chọn mục có ý nghĩa tương đương. Nếu không chắc, dừng lại và hỏi anh Gia.

---

## Quy tắc bắt buộc

- **Không tự nhập mật khẩu hay mã xác thực (2FA).** Khi Facebook, Meta hoặc GitHub yêu cầu đăng nhập hoặc xác minh, dừng lại và nhờ anh Gia tự làm.
- **Không bao giờ viết `FB_PAGE_TOKEN` (hay bất kỳ access token nào) vào khung chat**, ghi chú, bài đăng hay file. Chỉ sao chép thẳng từ trang Meta sang ô Secret trên GitHub.
- Không chạy quảng cáo, không thanh toán, không đổi cài đặt bảo mật tài khoản, không mời hay xoá quản trị viên.
- Không đăng gì lên fanpage ngoài **bài giới thiệu** ở bước A7 và **bài thử** ở phần D.
- Không dùng chữ "bé" khi viết về app. Dùng "con", "học sinh" hoặc "trẻ".

---

## Tài nguyên có sẵn (tải về máy rồi tải lên Facebook)

| Dùng cho | Link |
|---|---|
| Ảnh đại diện (1024×1024) | https://hoanggia87.github.io/BangCuuChuong/fanpage/avatar.png |
| Ảnh bìa (1640×624) | https://hoanggia87.github.io/BangCuuChuong/fanpage/cover.jpg |
| Ảnh cho bài giới thiệu (1200×630) | https://hoanggia87.github.io/BangCuuChuong/fanpage/gioi-thieu.jpg |
| Trang web của app | https://hoanggia87.github.io/BangCuuChuong/ |
| App Store | https://apps.apple.com/vn/app/id6849432709 |

Nếu trình duyệt không cho bạn chọn tệp để tải lên, hãy gửi các link trên cho anh Gia và nhờ anh ấy tự tải ảnh lên ở đúng bước đó.

---

## Phần A. Tạo fanpage

**A1. Tạo trang.** Mở https://www.facebook.com/pages/create
- **Tên trang:** `Cửu Chương Vui`
- **Hạng mục:** gõ và chọn `Ứng dụng` (App Page). Nếu được chọn thêm, chọn `Giáo dục` (Education).
- **Tiểu sử (Bio):** `Mỗi ngày một mẹo nhớ bảng cửu chương. App Cửu Chương Vui miễn phí cho iPhone, iPad.`
- Bấm **Tạo trang**.

**A2. Thông tin liên hệ** (bước "Hoàn tất thiết lập trang" hoặc mục Chỉnh sửa thông tin trang):
- **Trang web:** `https://hoanggia87.github.io/BangCuuChuong/`
- **Email:** `tranhoanggia1987@gmail.com`
- Bỏ qua số điện thoại, địa chỉ và giờ mở cửa.

**A3. Ảnh đại diện:** tải lên `avatar.png`. Giữ nguyên khung hình, không cắt thêm.

**A4. Ảnh bìa:** tải lên `cover.jpg`. Căn giữa sao cho dòng chữ "Cửu Chương Vui" và ba nhãn nằm trọn trong khung.

**A5. Tên người dùng (username):** trong phần cài đặt trang, mục *Tên người dùng*, thử lần lượt `cuuchuongvui`, `cuuchuongvui.app`, `cuuchuongvuiapp`, rồi lấy cái đầu tiên còn trống.

**A6. Nút hành động:** *Thêm nút* → chọn **Sử dụng ứng dụng** (Use App). Nếu không có thì chọn **Tìm hiểu thêm** (Learn More). Đặt link `https://apps.apple.com/vn/app/id6849432709`.

**A7. Bài giới thiệu (ghim lên đầu trang).** Tạo bài viết với ảnh `gioi-thieu.jpg` và nội dung:

```
Chào mừng ba mẹ đến với Cửu Chương Vui!

Mỗi tối lúc 20:00, trang sẽ đăng một mẹo nhớ bảng cửu chương ngắn gọn, có ví dụ và hình minh hoạ, để ba mẹ ôn cùng con chỉ trong vài phút.

Cửu Chương Vui là app miễn phí cho iPhone, iPad giúp học sinh tiểu học thuộc bảng nhân 1–9:
• Nghe đọc từng phép tính, hiểu phép nhân bằng hình chấm tròn
• Luyện mỗi lần một câu: chọn đáp án, bấm số hoặc nói đáp án
• Sai thì thử lại đến khi đúng, có gợi ý
• Không quảng cáo, không cần mạng, tiến độ đồng bộ iCloud

Tải miễn phí: https://apps.apple.com/vn/app/id6849432709
Chơi thử ngay trên web: https://hoanggia87.github.io/BangCuuChuong/#thu-ngay

#CửuChươngVui #BảngCửuChương #HọcToán #ToánLớp2 #ToánLớp3
```

Đăng bài, sau đó bấm dấu **…** trên bài → **Ghim lên đầu trang**.

**A8. Ghi lại** địa chỉ trang (URL) và tên người dùng để báo cho anh Gia ở phần E.

---

## Phần B. Tạo app Meta và lấy mã fanpage

**B1. Tài khoản nhà phát triển.** Mở https://developers.facebook.com/. Nếu chưa đăng ký, bấm **Get Started** và làm theo hướng dẫn. Nếu Meta yêu cầu xác minh số điện thoại hay email, nhờ anh Gia tự làm.

**B2. Tạo app.** Mở https://developers.facebook.com/apps → **Create app**.
- **Tên app:** `Cuu Chuong Vui Poster`. Email liên hệ: `tranhoanggia1987@gmail.com`.
- **Use case:** chọn **Manage everything on your Page** (Quản lý mọi thứ trên Trang).
- **Business portfolio:** chọn *I don't want to connect a business portfolio yet* (chưa kết nối).
- Hoàn tất tạo app. **Không** cần gửi app cho Meta duyệt (App Review) và **không** cần chuyển sang chế độ Live. App ở chế độ phát triển vẫn đăng được lên fanpage mà anh Gia làm quản trị viên.

**B3. Lấy mã người dùng.** Mở https://developers.facebook.com/tools/explorer
- **Meta App:** chọn `Cuu Chuong Vui Poster`.
- **User or Page:** chọn **Get User Access Token**.
- **Permissions:** thêm đủ 3 quyền `pages_show_list`, `pages_read_engagement`, `pages_manage_posts`.
- Bấm **Generate Access Token**. Ở hộp thoại hiện ra, chọn fanpage **Cửu Chương Vui** và cho phép tất cả quyền vừa chọn.

**B4. Đổi sang mã dài hạn.** Sao chép mã ở ô *Access Token*, mở https://developers.facebook.com/tools/debug/accesstoken, dán vào, bấm **Debug**. Kéo xuống cuối, bấm **Extend Access Token** (có thể phải nhập lại mật khẩu: nhờ anh Gia). Sao chép **mã mới** vừa hiện ra.

**B5. Lấy mã fanpage.** Quay lại Graph API Explorer:
- Dán mã dài hạn ở bước B4 vào ô *Access Token*.
- Ô truy vấn: chọn **GET**, nhập `me/accounts?fields=id,name,access_token`, bấm **Submit**.
- Trong kết quả, tìm mục có `"name": "Cửu Chương Vui"`:
  - `id` là **FB_PAGE_ID**. Con số này không bí mật, được phép báo lại cho anh Gia.
  - `access_token` là **FB_PAGE_TOKEN**. **Bí mật**, chỉ sao chép thẳng sang GitHub ở phần C.

**B6. Kiểm tra mã không hết hạn.** Dán `access_token` của fanpage vào https://developers.facebook.com/tools/debug/accesstoken → **Debug**. Cần thấy:
- **Type:** Page
- **Expires:** Never
- **Scopes:** có `pages_manage_posts`

Nếu *Expires* không phải *Never*, làm lại B4–B5 (bước B5 phải dùng mã đã gia hạn ở B4).

---

## Phần C. Lưu vào GitHub Secrets

Mở https://github.com/hoanggia87/BangCuuChuong/settings/secrets/actions (cần đăng nhập GitHub bằng tài khoản `hoanggia87`; nếu chưa đăng nhập, nhờ anh Gia).

1. **New repository secret** → Name: `FB_PAGE_ID` → Secret: dán `id` của fanpage → **Add secret**.
2. **New repository secret** → Name: `FB_PAGE_TOKEN` → Secret: dán `access_token` của fanpage → **Add secret**.

Hai tên phải đúng **chính xác** như trên, viết hoa, có dấu gạch dưới.

---

## Phần D. Chạy thử và đăng mẹo đầu tiên

Mở https://github.com/hoanggia87/BangCuuChuong/actions/workflows/fanpage.yml

**D1. Chạy xem trước:** **Run workflow** → để nguyên ô **dry_run** đang được chọn → **Run workflow**. Đợi khoảng 30 giây, mở lượt chạy mới nhất → job **post** → bước **Đăng mẹo tiếp theo**. Log cần có dòng `Mẹo nhớ #1: Bảng 9: cộng các chữ số luôn bằng 9` và `(Chạy thử, không đăng.)`.

**D2. Đăng thật:** **Run workflow** lần nữa, **bỏ chọn dry_run** → **Run workflow**. Log cần có dòng `Đã đăng mẹo #1: post …`. Mở fanpage kiểm tra: có bài kèm ảnh "MẸO NHỚ #1".

**Xử lý lỗi thường gặp** (đọc trong log của bước "Đăng mẹo tiếp theo"):

| Lỗi trong log | Cách xử lý |
|---|---|
| `Chưa cấu hình FB_PAGE_ID và FB_PAGE_TOKEN` | Kiểm tra lại tên hai Secret ở phần C |
| `Invalid OAuth access token` hoặc `Error validating access token` | Sao chép thiếu hoặc nhầm mã: làm lại B5, cập nhật Secret `FB_PAGE_TOKEN` |
| `(#200)` hoặc `permission` | Mã thiếu quyền `pages_manage_posts`, hoặc đang dùng mã người dùng thay vì mã fanpage: làm lại B3–B5 |
| `Ảnh chưa có trên GitHub Pages` | Đợi vài phút rồi chạy lại |
| `Hôm nay đã đăng mẹo #…` | Bình thường: mỗi ngày chỉ đăng một mẹo |

Không chạy D2 quá một lần trong ngày. Nếu D2 đã đăng thành công thì dừng.

---

## Phần E. Báo lại cho anh Gia

Gửi một tin nhắn ngắn gồm:
- Link fanpage và tên người dùng đã đặt.
- `FB_PAGE_ID` (được phép chia sẻ).
- Kết quả D1, D2: thành công hay lỗi gì (dán đúng dòng lỗi trong log).
- Những bước bạn phải nhờ anh Gia tự làm, hoặc còn chưa làm được.

**Tuyệt đối không** đưa `FB_PAGE_TOKEN` hay bất kỳ access token nào vào tin nhắn.
