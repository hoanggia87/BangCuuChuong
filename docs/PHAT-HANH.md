# Phát hành "Cửu Chương Vui" lên App Store

## 1. Định hướng đề xuất

| Việc cần chọn | Đề xuất | Lý do |
|---|---|---|
| Giá | **Miễn phí, không quảng cáo, không mua trong app** | App cho trẻ em: quảng cáo bên thứ ba gần như bị cấm trong mục Kids (Guideline 1.3), duyệt nhanh nhất khi không có. |
| Mục | **Education + Kids Category, nhóm tuổi 6–8** | Đúng đối tượng lớp 2–3. Nằm trong mục Kids thì app được giới thiệu cho phụ huynh, nhưng cũng bị soát kỹ hơn. |
| Dữ liệu | **Không thu thập gì** (Privacy: "Data Not Collected") | App chạy offline, tiến độ chỉ lưu trên máy. Đã có `PrivacyInfo.xcprivacy`. |
| Thiết bị | iPhone + iPad, iOS 17+ | Nhiều bé dùng iPad của bố mẹ. |
| Trả lời bằng giọng nói | Tùy chọn, mặc định tắt; chỉ xin quyền micro khi phụ huynh chọn "Nói 🎤" | Tiếng Việt chưa nhận dạng ngay trên máy được, iOS gửi âm thanh lên máy chủ Apple (hộp xin quyền của iOS nói rõ điều này). Người duyệt app Kids sẽ để ý chỗ này. |
| Tài khoản | Apple Developer cá nhân (team R552MAJWNT) | Trên store hiện tên người bán là tên cá nhân. |

> Nếu sau này muốn có doanh thu: nên làm 1 lần mua "Mở khóa đầy đủ" và đặt **parental gate** (cổng phụ huynh, ví dụ bắt giải một phép tính người lớn) trước màn mua. Không nên dùng AdMob cho app Kids.

## 2. Checklist trước khi nộp

- [ ] Chốt tên trên store (≤ 30 ký tự) và kiểm tra tên chưa bị ai dùng trên App Store Connect. Gợi ý: "Cửu Chương Vui – Bé học nhân", "Cửu Chương Vui: Học bảng nhân".
- [ ] Chốt bundle id (đang để `vn.hoanggia.bangcuuchuong`; **không đổi được sau khi nộp**).
- [x] Chính sách quyền riêng tư: https://hoanggia87.github.io/BangCuuChuong/privacy.html (GitHub Pages từ `docs/`). Hỗ trợ: https://hoanggia87.github.io/BangCuuChuong/support.html
- [ ] Thử trên máy thật: âm thanh, giọng đọc tiếng Việt, rung, xoay iPad.
- [ ] Thử chế độ "Nói 🎤" với giọng của bé: các số 11–19 ("mười lăm"), số tròn chục, nói tắt ("hai tư"), chỗ có tiếng ồn.
- [ ] Cho 1–2 bé dùng thử 15 phút qua TestFlight, xem bé bấm có bị nhầm chỗ nào.
- [ ] Chụp ảnh màn hình: iPhone 6.9" (1320×2868) và iPad 13" (2064×2752). Bản debug có cờ chạy sẵn từng màn (xem bên dưới).
- [ ] Upload: `sh tools/release_testflight.sh` (archive + ký + upload bằng API key) → TestFlight → Submit.

### Điền trên App Store Connect

- **Age Rating**: trả lời "None" cho mọi mục → 4+. Chọn **Made for Kids → 6–8**.
- **App Privacy**: "Data Not Collected".
- **Category**: Education (phụ: Games › Educational hoặc để trống).
- **Content Rights**: không dùng nội dung của bên thứ ba.
- **Export Compliance**: đã khai `ITSAppUsesNonExemptEncryption = NO` trong Info.plist.
- **Ghi chú cho người duyệt** (tiếng Anh): "The app works offline and collects no data. No ads, no in-app purchases, no external links. Microphone and Apple Speech Recognition are requested only when a parent selects the optional 'speak the answer' mode in Practice settings; the recognized text is only used to check the number and is never stored or transmitted by the app."
- **App Privacy**: app không nhận và không lưu dữ liệu giọng nói (chỉ dịch vụ của Apple xử lý) nên vẫn khai "Data Not Collected". Nếu Apple hỏi lại thì giải thích như ghi chú trên; trường hợp xấu nhất là khai thêm "Audio Data – App Functionality – không liên kết danh tính".

## 3. Nội dung mô tả (nháp)

**Phụ đề (≤ 30 ký tự):** Học bảng nhân 1–9 thật vui

**Từ khóa (≤ 100 ký tự):** `bảng nhân,cửu chương,toán lớp 2,toán lớp 3,phép nhân,học toán,bé học,tiểu học,luyện toán`

**Mô tả:**

> Cửu Chương Vui giúp bé tiểu học thuộc bảng nhân từ 1 đến 9 qua những màn chơi ngắn, nhiều màu sắc.
>
> 📖 HỌC: Mỗi bảng nhân có một bạn thú dễ thương. Bé chạm vào từng phép tính để nghe đọc và xem giải thích bằng hình chấm tròn ("5 được lấy 3 lần"). Có thể che kết quả để tự kiểm tra, hoặc nghe đọc cả bảng.
>
> ✏️ LUYỆN TẬP: Mỗi lần một câu, số to, dễ bấm. Bố mẹ chọn được:
> • một hay nhiều bảng nhân
> • hỏi lần lượt hoặc xáo trộn
> • 10, 20, 30 câu, mỗi phép một lần, hoặc luyện thoải mái đến khi muốn dừng
> • dạng 5 × 3 = ? hoặc 5 × ? = 15
> • chọn 1 trong 4 đáp án, tự bấm số, hoặc nói đáp án 🎤
> • đồng hồ đếm giờ (tùy chọn)
> Sai thì bé làm lại đến khi đúng, có gợi ý sau 2 lần sai. Câu sai được hỏi lại sau vài câu để bé nhớ lâu.
>
> 🏆 THÀNH TÍCH: Sao cho từng bảng và bảng màu 90 phép tính để bố mẹ biết bé đã thuộc phần nào.
>
> ✅ Không quảng cáo, không mua trong ứng dụng, không cần mạng, không thu thập dữ liệu.

## 4. Chụp ảnh màn hình

Bản Debug nhận tham số khi chạy (`xcrun simctl launch <sim> vn.hoanggia.bangcuuchuong ...`):

| Tham số | Màn hình |
|---|---|
| `-demoProgress` | Điền sẵn tiến độ mẫu (sao, bảng thành tích) |
| `-route learn` / `-route table5` / `-route achievements` | Mở thẳng màn tương ứng |
| `-route practice -autostart` | Vào luyện tập ngay |
| `-keypad` / `-voice` | Dùng bàn phím số / nói đáp án |
| `-demoWrong` | Trả lời sai sẵn 2 lần (thấy thông báo + gợi ý) |

Ảnh cho store nên thêm khung + chữ giới thiệu ngắn, ví dụ "Nghe đọc từng phép tính", "Sai thì thử lại, có gợi ý".

## 5. Những lý do Apple hay từ chối app Kids (để tránh)

- Có link ra web, nút đánh giá hay mua hàng mà không có cổng phụ huynh. App hiện không có những thứ này.
- Dùng SDK quảng cáo hoặc analytics bên thứ ba (Firebase Analytics, AdMob…). Đừng thêm vào.
- Thiếu link chính sách quyền riêng tư.
- Ảnh chụp màn hình không đúng với app thật.
