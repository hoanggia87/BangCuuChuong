# Cửu Chương Vui (BangCuuChuong)

App iOS SwiftUI giúp học sinh tiểu học ôn bảng cửu chương 1–9. **App Store:** https://apps.apple.com/vn/app/id6849432709 Offline, không quảng cáo, không thu thập dữ liệu.

- **Học**: 9 bảng, chạm từng dòng để nghe đọc (giọng vi-VN của iOS) và xem giải thích bằng chấm tròn; che kết quả; đọc cả bảng.
- **Luyện tập**: mỗi lần 1 câu (trả lời bằng chọn đáp án, bấm số hoặc nói); chọn 1 hoặc nhiều bảng, lần lượt hoặc xáo trộn, 10/20/30 câu, mỗi phép 1 lần, hoặc không giới hạn; dạng `a × b = ?` / `a × ? = c`; chọn đáp án hoặc tự bấm số; đồng hồ; sai thì thử lại đến khi đúng (có gợi ý); hỏi lại câu sai.
- **Thành tích**: sao từng bảng + bảng màu 90 phép tính.

## Chạy

```sh
xcodegen generate          # .xcodeproj không commit
open BangCuuChuong.xcodeproj
```

Test: `xcodebuild -scheme BangCuuChuong -destination 'platform=iOS Simulator,name=iPhone 17' test`

Icon: `swift scripts/make_icon.swift BangCuuChuong/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`

Phát hành: `sh tools/release_testflight.sh`; checklist ở [docs/PHAT-HANH.md](docs/PHAT-HANH.md).

Privacy: https://hoanggia87.github.io/BangCuuChuong/privacy.html · Hỗ trợ: https://hoanggia87.github.io/BangCuuChuong/support.html
