# Tự đăng "Mẹo nhớ bảng cửu chương" lên fanpage

Mỗi ngày **20:00 giờ Việt Nam**, GitHub Actions (`.github/workflows/fanpage.yml`) chạy `tools/fb/post_tip.mjs`:
đọc các bài đã đăng trên fanpage, tìm "Mẹo nhớ #N:" mới nhất rồi đăng mẹo N+1 (ảnh + nội dung). Mỗi ngày tối đa một mẹo.

- Nội dung: `social/tips.json` (tiêu đề, giải thích, ví dụ, câu thêm).
- Ảnh: `docs/social/meo-XX.jpg` (1080×1350), đăng qua GitHub Pages để Facebook lấy ảnh.
- Kiểm tra phép tính: `python3 social/check_tips.py` (workflow cũng chạy trước khi đăng).

## Cài đặt lần đầu (chỉ làm một lần)

1. **Tạo fanpage**: https://www.facebook.com/pages/create
2. **Tạo app Meta**: https://developers.facebook.com/apps → **Create app** → chọn mục đích *Quản lý mọi thứ trên Trang* (Manage everything on your Page) → đặt tên, ví dụ "Cuu Chuong Vui Poster". Không cần gửi duyệt app: app ở chế độ phát triển vẫn đăng được lên fanpage mà bạn là quản trị viên.
3. **Lấy mã người dùng**: https://developers.facebook.com/tools/explorer → chọn app vừa tạo → *User or Page*: **Get User Access Token** → tick các quyền `pages_show_list`, `pages_read_engagement`, `pages_manage_posts` → **Generate Access Token** → đăng nhập và chọn fanpage.
4. **Đổi sang mã dài hạn**: https://developers.facebook.com/tools/debug/accesstoken → dán mã vừa lấy → **Debug** → **Extend Access Token** → sao chép mã mới.
5. **Lấy mã fanpage**: quay lại Graph API Explorer, dán mã dài hạn vào ô Access Token, gọi `GET me/accounts?fields=id,name,access_token`. Ở dòng có tên fanpage:
   - `id` → dùng cho **FB_PAGE_ID**
   - `access_token` → dùng cho **FB_PAGE_TOKEN** (dán vào trang Debug ở bước 4 để chắc chắn *Expires: Never*).
6. **Lưu vào GitHub Secrets**: https://github.com/hoanggia87/BangCuuChuong/settings/secrets/actions → **New repository secret** → tạo `FB_PAGE_ID` và `FB_PAGE_TOKEN`.
   Hoặc trong Terminal: `gh secret set FB_PAGE_ID` và `gh secret set FB_PAGE_TOKEN` rồi dán khi được hỏi.
7. **Chạy thử**: https://github.com/hoanggia87/BangCuuChuong/actions/workflows/fanpage.yml → **Run workflow** (để nguyên *dry_run*) → xem nội dung trong log. Muốn đăng mẹo #1 ngay: chạy lại và bỏ chọn *dry_run*.

**FB_PAGE_TOKEN giống mật khẩu fanpage**: không dán vào chat, email hay commit. Đổi mật khẩu Facebook hoặc gỡ app thì mã hết hiệu lực; khi đó workflow báo lỗi và GitHub gửi email, chỉ cần làm lại bước 3–6.

## Thêm mẹo mới

1. Thêm mục vào `social/tips.json` (id tiếp theo).
2. `python3 social/check_tips.py`
3. `swift social/render.swift social/tips.json docs/social`
4. Commit và push. Lần chạy kế tiếp sẽ đăng mẹo mới.

## Lưu ý

- Với repo public, GitHub **tự tắt lịch chạy sau 60 ngày repo không có commit** (có gửi email cảnh báo). Chỉ cần thêm mẹo mới hoặc bấm *Enable workflow* trong tab Actions.
- Hết mẹo thì workflow chỉ ghi "Đã đăng hết" và không đăng gì.
- Đăng tay một mẹo cụ thể: Run workflow → điền *tip_id*, chọn *force*.
