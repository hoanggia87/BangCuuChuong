// Vẽ các lớp hình cho video dọc 1080×1920 (cùng phong cách app): nền + khung điện thoại + chân trang,
// mặt nạ bo góc màn hình, chữ tiêu đề theo từng đoạn, màn kết.
// Chạy: swift video/assets.swift video/v06.json video/build/v06
import SwiftUI
import AppKit
import ImageIO
import CoreImage

let storeURL = "https://apps.apple.com/vn/app/id6849432709"

/// Mã QR sắc nét (không nội suy) dẫn tới trang App Store.
func qrImage(_ text: String) -> CGImage {
    let f = CIFilter(name: "CIQRCodeGenerator")!
    f.setValue(Data(text.utf8), forKey: "inputMessage")
    f.setValue("M", forKey: "inputCorrectionLevel")
    let out = f.outputImage!.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    return CIContext().createCGImage(out, from: out.extent)!
}

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
let sun = hex(0xF9B442), sunLight = hex(0xFCC86A), cream = hex(0xFFF8EC), ink = hex(0x262B28)
let green = hex(0x2F8F68), titleGreen = hex(0x2B6E4E)
func rounded(_ s: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: s, weight: w, design: .rounded) }

struct Spec: Decodable {
    struct Caption: Decodable { let title: String; let subtitle: String?; let start: Double; let end: Double }
    let captions: [Caption]
}

/// Vị trí màn hình điện thoại trong khung 1080×1920 (dùng chung với compose.sh).
enum Layout {
    static let phoneWidth: CGFloat = 640
    static let phoneHeight: CGFloat = 1391      // 640 × 2868/1320
    static let phoneX: CGFloat = 220
    static let phoneY: CGFloat = 372
    static let corner: CGFloat = 70
}

struct Outlined: View {
    let text: String; let size: CGFloat; var color = titleGreen
    var body: some View {
        let o: [CGSize] = [.init(width: -5, height: 0), .init(width: 5, height: 0), .init(width: 0, height: -5), .init(width: 0, height: 5),
                           .init(width: -4, height: -4), .init(width: 4, height: -4), .init(width: -4, height: 4), .init(width: 4, height: 4)]
        ZStack { ForEach(o.indices, id: \.self) { Text(text).foregroundStyle(.white).offset(o[$0]) }; Text(text).foregroundStyle(color) }
            .font(rounded(size, .black)).multilineTextAlignment(.center)
    }
}

struct Background: View {
    let icon: NSImage
    var body: some View {
        ZStack(alignment: .topLeading) {
            sun
            Circle().fill(sunLight).frame(width: 900).offset(x: 560, y: -380)
            Circle().fill(sunLight.opacity(0.75)).frame(width: 760).offset(x: -420, y: 1420)
            // khung điện thoại
            RoundedRectangle(cornerRadius: Layout.corner + 16, style: .continuous)
                .fill(ink.opacity(0.18))
                .frame(width: Layout.phoneWidth + 32, height: Layout.phoneHeight + 32)
                .offset(x: Layout.phoneX - 16 + 14, y: Layout.phoneY - 16 + 18)
            RoundedRectangle(cornerRadius: Layout.corner + 16, style: .continuous)
                .fill(ink)
                .frame(width: Layout.phoneWidth + 32, height: Layout.phoneHeight + 32)
                .offset(x: Layout.phoneX - 16, y: Layout.phoneY - 16)
            // chân trang
            HStack(spacing: 16) {
                Image(nsImage: icon).resizable().frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(ink, lineWidth: 3))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Cửu Chương Vui").font(rounded(34, .black)).foregroundStyle(ink)
                    Text("Miễn phí trên App Store").font(rounded(24, .bold)).foregroundStyle(ink.opacity(0.8))
                }
            }
            .frame(width: 1080)
            .offset(y: 1800)
        }
        .frame(width: 1080, height: 1920, alignment: .topLeading)
    }
}

struct Mask: View {
    var body: some View {
        ZStack { Color.black; RoundedRectangle(cornerRadius: Layout.corner, style: .continuous).fill(.white) }
            .frame(width: Layout.phoneWidth, height: Layout.phoneHeight)
    }
}

struct CaptionView: View {
    let caption: Spec.Caption
    var body: some View {
        VStack(spacing: 10) {
            Outlined(text: caption.title, size: 74)
            if let sub = caption.subtitle {
                Text(sub).font(rounded(38, .heavy)).foregroundStyle(ink)
                    .padding(.horizontal, 26).padding(.vertical, 10)
                    .background(Capsule().fill(cream)).overlay(Capsule().stroke(ink, lineWidth: 3))
            }
        }
        .frame(width: 1080, height: 340)
    }
}

struct EndCard: View {
    let icon: NSImage
    let qr: CGImage
    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 900).offset(x: 360, y: -760)
            VStack(spacing: 30) {
                Image(nsImage: icon).resizable().frame(width: 250, height: 250)
                    .clipShape(RoundedRectangle(cornerRadius: 70, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 70, style: .continuous).stroke(ink, lineWidth: 6))
                Outlined(text: "Cửu Chương Vui", size: 92)
                Text("Học bảng cửu chương\nnghe đọc · hình minh hoạ · thi đấu")
                    .font(rounded(40, .bold)).foregroundStyle(ink).multilineTextAlignment(.center)
                Text("Tải miễn phí trên App Store")
                    .font(rounded(44, .black)).foregroundStyle(.white)
                    .padding(.horizontal, 44).padding(.vertical, 24)
                    .background(RoundedRectangle(cornerRadius: 26).fill(hex(0x111111)))
                Text("iPhone · iPad · Không quảng cáo").font(rounded(32, .heavy)).foregroundStyle(ink.opacity(0.8))
                VStack(spacing: 12) {
                    Image(decorative: qr, scale: 1).interpolation(.none).resizable()
                        .frame(width: 330, height: 330)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white))
                    Text("Quét để tải app").font(rounded(36, .black)).foregroundStyle(ink)
                }
                .padding(22)
                .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(cream))
                .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).stroke(ink, lineWidth: 5))
            }
        }
        .frame(width: 1080, height: 1920)
    }
}

@MainActor func save<V: View>(_ view: V, _ url: URL, alpha: Bool) {
    let r = ImageRenderer(content: view); r.scale = 1
    let img = r.cgImage!
    let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
}

MainActor.assumeIsolated {
    let args = CommandLine.arguments
    let root = URL(fileURLWithPath: args[0]).deletingLastPathComponent().deletingLastPathComponent()
    let spec = try! JSONDecoder().decode(Spec.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
    let out = URL(fileURLWithPath: args[2])
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    let icon = NSImage(contentsOf: root.appendingPathComponent("BangCuuChuong/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))!
    save(Background(icon: icon), out.appendingPathComponent("bg.png"), alpha: false)
    save(Mask(), out.appendingPathComponent("mask.png"), alpha: false)
    save(EndCard(icon: icon, qr: qrImage(storeURL)), out.appendingPathComponent("end.png"), alpha: false)
    for (i, c) in spec.captions.enumerated() {
        save(CaptionView(caption: c), out.appendingPathComponent("cap\(i).png"), alpha: true)
    }
    print("ok", spec.captions.count, "captions")
}
