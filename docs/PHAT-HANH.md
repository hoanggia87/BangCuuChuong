# Phát hành "Cửu Chương Vui" lên App Store

Làm giống Sao Thưởng và Vui Học Toán: miễn phí, không quảng cáo, không IAP, danh mục **Education 4+**, **không** đăng ký mục Kids.
Nội dung điền vào App Store Connect (tên, phụ đề, mô tả, từ khoá, ghi chú cho người duyệt): [marketing.md](marketing.md).

## Lưu ý từ lần bị từ chối của Vui Học Toán

Guideline 2.3.8: app không nằm trong mục Kids thì **không dùng chữ "bé"** ở ảnh chụp, phụ đề, mô tả và trong app. App này đã thay hết bằng cách nói trung tính ("Chưa đúng, thử lại nhé!", "Hôm nay học bảng nào?"…). Khi thêm chữ mới, giữ nguyên quy ước này.

## Các bước

1. [x] Repo public: https://github.com/hoanggia87/BangCuuChuong — GitHub Pages từ `main /docs`.
2. [x] Privacy: https://hoanggia87.github.io/BangCuuChuong/privacy.html · Hỗ trợ: https://hoanggia87.github.io/BangCuuChuong/support.html
3. [x] Bundle ID `vn.hoanggia.bangcuuchuong` đã đăng ký (team R552MAJWNT).
4. [x] Tạo app trên App Store Connect (web, API không tạo được): My Apps → + → New App → iOS, tên `Cửu Chương Vui`, Vietnamese, bundle `vn.hoanggia.bangcuuchuong`, SKU `cuuchuongvui`, Full Access.
5. [x] Upload build: `sh tools/release_testflight.sh` (archive + ký + upload bằng API key, mã key/issuer ở `~/.appstoreconnect/asc.env`).
6. [x] Điền metadata, danh mục, độ tuổi, giá, ảnh chụp (có thể làm qua API), App Privacy "Data Not Collected" (chỉ làm được trên web).
7. [x] Thử TestFlight trên máy thật: âm thanh, giọng đọc, chế độ "Nói" (11–19, số tròn chục, "hai tư"), xoay iPad.
8. [x] Submit for Review: 1.0.0 (build 202612191144) nộp 2026-12-19, phát hành tự động khi được duyệt. 1.0.1 (iCloud, build 202612202137) nộp 2026-12-20. **Đã lên App Store** (READY_FOR_SALE): https://apps.apple.com/vn/app/id6849432709

Lần đầu nộp bị chặn vì thiếu App Privacy (Publish) và 2 biểu mẫu App Compliance mới (bảo mật, AI) — chỉ điền được trên web.

## Ảnh chụp màn hình

`sh tools/store_screenshots.sh` → `store/screenshots/iphone-69` (1320×2868) và `store/screenshots/ipad-13` (2064×2752).

Bản Debug nhận tham số khi chạy (`xcrun simctl launch <sim> vn.hoanggia.bangcuuchuong ...`):

| Tham số | Tác dụng |
|---|---|
| `-demoProgress` | Điền sẵn tiến độ mẫu |
| `-route learn` / `-route table5` / `-route achievements` / `-route practice` | Mở thẳng màn tương ứng |
| `-expand 3` | Mở sẵn phần giải thích dòng ×3 ở màn bảng nhân |
| `-autostart` | Vào luyện tập ngay với cài đặt hiện tại |
| `-facts 3x4,6x7` | Luyện đúng các phép này theo thứ tự |
| `-tables 2,5` | Chọn bảng |
| `-choices` / `-keypad` / `-voice` | Cách trả lời |
| `-showAnswer` | Sai thì hiện đáp án rồi qua câu |
| `-demoWrong` | Trả lời sai sẵn 2 lần |
| `-scrollBottom` | Cuộn màn cài đặt xuống cuối |
| `-missing` / `-readAloud` / `-timer 10` | Dạng 5 × ? = 15 / bật đọc to câu hỏi / đồng hồ 10 giây |
| `-demoVoice` | Màn "Nói" ở trạng thái đang nghe "hai mươi tư" (không bật micro thật) |
| `-demoResult` | Làm hết lượt `-facts` (sai câu 2 và 5) rồi hiện màn kết quả |
| `-hideAnswers` | Màn bảng nhân với "Che kết quả" đang bật |
| `-route ranking -demoRanking` | Màn xếp hạng với dữ liệu mẫu (simulator không đăng nhập Game Center được) |
| `-rankTable 7` (`-allTime`) / `-challenge 7` / `-challengeStart` / `-demoChallengeDone` | Mở bảng xếp hạng bảng 7 (mọi thời điểm) / mở màn thi bảng 7 / tự bấm Bắt đầu / màn kết quả mẫu |

Chụp bằng `xcrun simctl launch` thì viết tham số trực tiếp; trong zsh, biến kiểu `$F="-facts 3x4"` không bị tách thành hai tham số.

## Lý do Apple hay từ chối (tránh)

- Chữ "bé"/ngụ ý chỉ cho trẻ em khi không ở mục Kids (2.3.8).
- Ảnh chụp không đúng với app thật.
- Xin quyền mà không giải thích rõ (micro/nhận dạng giọng nói chỉ xin khi chọn chế độ "Nói", đã ghi trong Review Notes).
- Thêm SDK quảng cáo/analytics thì phải khai App Privacy lại.

## Ra bản mới

1. Tăng `MARKETING_VERSION` trong `project.yml`, sửa mục "What's New" trong `docs/marketing.md`.
2. `sh tools/release_testflight.sh` (archive + ký + upload).
3. `node tools/asc/setup_store.mjs` (tự tạo phiên bản mới, điền nội dung; ảnh chụp tự chép từ bản trước, thêm `--screenshots` nếu muốn thay ảnh).
4. `node tools/asc/submit_version.mjs <build>`: chờ build xử lý xong, gắn build, bật Game Center cho phiên bản, đưa phiên bản + bảng xếp hạng chưa duyệt vào hồ sơ và nộp.

Bật thêm capability (như iCloud ở 1.0.1) thì profile "BangCuuChuong App Store" bị vô hiệu: phải xoá và tạo lại profile cùng tên (API `/v1/profiles`).

## Game Center (từ 1.1.0)

- 20 bảng xếp hạng tạo bằng `node tools/asc/setup_game_center.mjs` (mã khớp `Leaderboards` trong `BangCuuChuong/Model/Challenge.swift`).
- Bảng tuần lặp 7 ngày từ thứ Hai 28/12/2026 00:00 giờ VN (Apple không cho ngày bắt đầu trong quá khứ, chỉ nhận `FREQ=DAILY;INTERVAL=7`, `PT168H`).
- Bảng xếp hạng mới có "phiên bản" riêng (API v2, trạng thái PREPARE_FOR_SUBMISSION) và phải nằm trong cùng hồ sơ nộp với phiên bản app (`submit_version.mjs` tự làm). 1.1.0 nộp 2026-12-22 kèm 20 bảng.
