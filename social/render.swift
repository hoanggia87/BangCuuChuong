// Vẽ ảnh cho fanpage, cùng phong cách với app (SwiftUI, font bo tròn):
//   social/tips.json     → docs/social/meo-XX.jpg        ("Mẹo nhớ")
//   social/features.json → docs/social/tinh-nang-XX.jpg  ("Tính năng", ảnh màn hình lấy từ social/screens/)
// Chạy: swift social/render.swift   (docs/ được đăng lên GitHub Pages để Facebook lấy ảnh)
import SwiftUI
import AppKit
import ImageIO

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
let sun = hex(0xF9B442), sunLight = hex(0xFCC86A), cream = hex(0xFFF8EC), ink = hex(0x262B28)
let green = hex(0x2F8F68), titleGreen = hex(0x2B6E4E), orange = hex(0xF39C2C), ochre = hex(0xC08A2B)
func rounded(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font { .system(size: size, weight: weight, design: .rounded) }

struct Example: Decodable {
    let left: String      // ví dụ "9 × 8 = 72"
    let right: String?    // ví dụ "7 + 2 = 9"
}
struct Tip: Decodable {
    let id: Int
    let title: String     // tiêu đề lớn, dùng \n để xuống dòng
    let body: String?     // 1–2 câu giải thích
    let examples: [Example]
}

/// Chữ xanh viền trắng như tiêu đề trong app.
struct OutlinedTitle: View {
    let text: String
    let size: CGFloat
    var body: some View {
        let o: [CGSize] = [.init(width: -4, height: 0), .init(width: 4, height: 0), .init(width: 0, height: -4), .init(width: 0, height: 4),
                           .init(width: -3, height: -3), .init(width: 3, height: -3), .init(width: -3, height: 3), .init(width: 3, height: 3)]
        ZStack(alignment: .leading) {
            ForEach(o.indices, id: \.self) { i in Text(text).foregroundStyle(.white).offset(o[i]) }
            Text(text).foregroundStyle(titleGreen)
        }
        .font(rounded(size, .black))
        .lineSpacing(-6)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Tô màu phép tính: số đen, dấu × = xanh.
func equation(_ s: String, size: CGFloat) -> Text {
    var out = Text("")
    for ch in s {
        let piece = Text(String(ch))
        out = out + (("×=+−:→●".contains(ch)) ? piece.foregroundColor(green) : piece.foregroundColor(ink))
    }
    return out.font(rounded(size, .black))
}

struct TipCard: View {
    let tip: Tip
    let icon: NSImage

    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 900).offset(x: 480, y: -620)
            Circle().fill(sunLight.opacity(0.7)).frame(width: 700).offset(x: -520, y: 640)

            VStack(alignment: .leading, spacing: 30) {
                HStack(spacing: 16) {
                    Image(nsImage: icon).resizable().frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ink, lineWidth: 3))
                    Text("Cửu Chương Vui").font(rounded(36)).foregroundStyle(ink)
                    Spacer()
                    Text("MẸO NHỚ #\(tip.id)")
                        .font(rounded(28, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 22).padding(.vertical, 10)
                        .background(Capsule().fill(green))
                        .overlay(Capsule().stroke(ink, lineWidth: 3))
                }

                Spacer(minLength: 0)

                OutlinedTitle(text: tip.title, size: 72)

                if let body = tip.body {
                    Text(body).font(rounded(32, .bold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(tip.examples.indices, id: \.self) { i in
                        let e = tip.examples[i]
                        HStack(spacing: 18) {
                            equation(e.left, size: 46)
                            if let r = e.right {
                                Spacer(minLength: 10)
                                equation(r, size: 40)
                                    .padding(.horizontal, 16).padding(.vertical, 4)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(hex(0xFCE3BD).opacity(0.6)))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(ochre, style: StrokeStyle(lineWidth: 2.5, dash: [8, 6])))
                            }
                        }
                    }
                }
                .padding(.horizontal, 36).padding(.vertical, 30)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(cream))
                .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous).stroke(ink, lineWidth: 5))

                Spacer(minLength: 0)

                HStack {
                    Text("Lưu lại để ôn cùng con mỗi ngày").font(rounded(30, .bold)).foregroundStyle(ink)
                    Spacer()
                    Text("Tải miễn phí trên App Store")
                        .font(rounded(26, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 22).padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(hex(0x111111)))
                }
            }
            .padding(64)
        }
        .frame(width: 1080, height: 1350)
    }
}

struct Feature: Decodable {
    let id: Int
    let title: String
    let body: String
    let bullets: [String]
    let screens: [String]
}

/// Màn hình app trong khung điện thoại (hoặc máy tính bảng).
struct DeviceFrame: View {
    let image: NSImage
    let width: CGFloat
    var tablet = false
    var body: some View {
        Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).frame(width: width)
            .clipShape(RoundedRectangle(cornerRadius: tablet ? 22 : 40, style: .continuous))
            .padding(tablet ? 10 : 11)
            .background(RoundedRectangle(cornerRadius: tablet ? 30 : 50, style: .continuous).fill(ink))
            .background(RoundedRectangle(cornerRadius: tablet ? 30 : 50, style: .continuous).fill(ink.opacity(0.18)).offset(x: 14, y: 16))
    }
}

struct FeatureCard: View {
    let feature: Feature
    let icon: NSImage
    let screens: [NSImage]

    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 900).offset(x: 480, y: -620)
            Circle().fill(sunLight.opacity(0.7)).frame(width: 700).offset(x: -520, y: 640)

            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 16) {
                    Image(nsImage: icon).resizable().frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ink, lineWidth: 3))
                    Text("Cửu Chương Vui").font(rounded(36)).foregroundStyle(ink)
                    Spacer()
                    Text("TÍNH NĂNG #\(feature.id)")
                        .font(rounded(28, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 22).padding(.vertical, 10)
                        .background(Capsule().fill(orange))
                        .overlay(Capsule().stroke(ink, lineWidth: 3))
                }

                OutlinedTitle(text: feature.title, size: 70)

                HStack(alignment: .center, spacing: 34) {
                    VStack(alignment: .leading, spacing: 22) {
                        Text(feature.body).font(rounded(31, .bold)).foregroundStyle(ink)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(alignment: .leading, spacing: 18) {
                            ForEach(feature.bullets.indices, id: \.self) { i in
                                HStack(alignment: .top, spacing: 14) {
                                    Circle().fill(green).frame(width: 18, height: 18).padding(.top, 10)
                                    Text(feature.bullets[i]).font(rounded(28, .bold)).foregroundStyle(ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(26)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(cream))
                        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(ink, lineWidth: 4))
                    }
                    .frame(width: 520)

                    ZStack {
                        if screens.count > 1 {
                            DeviceFrame(image: screens[1], width: 330, tablet: true).rotationEffect(.degrees(-4)).offset(x: -40, y: -90)
                            DeviceFrame(image: screens[0], width: 230).rotationEffect(.degrees(4)).offset(x: 70, y: 120)
                        } else {
                            DeviceFrame(image: screens[0], width: 340).rotationEffect(.degrees(3))
                        }
                    }
                    .frame(width: 380, height: 780)
                }

                Spacer(minLength: 0)

                HStack {
                    Text("Thử ngay trong app, miễn phí").font(rounded(30, .bold)).foregroundStyle(ink)
                    Spacer()
                    Text("Tải miễn phí trên App Store")
                        .font(rounded(26, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 22).padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(hex(0x111111)))
                }
            }
            .padding(64)
        }
        .frame(width: 1080, height: 1350)
    }
}

@MainActor func saveJPEG<V: View>(_ view: V, to url: URL) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    guard let image = renderer.cgImage else { fatalError("render \(url.lastPathComponent)") }
    let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    CGImageDestinationFinalize(dest)
    print("wrote \(url.lastPathComponent)")
}

MainActor.assumeIsolated {
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
    let social = root.appendingPathComponent("social")
    let outDir = root.appendingPathComponent("docs/social")
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    let icon = NSImage(contentsOf: root.appendingPathComponent("BangCuuChuong/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))!
    let only = CommandLine.arguments.dropFirst().first   // "tips" hoặc "features" để vẽ một loại

    if only != "features" {
        let tips = try! JSONDecoder().decode([Tip].self, from: Data(contentsOf: social.appendingPathComponent("tips.json")))
        for tip in tips {
            saveJPEG(TipCard(tip: tip, icon: icon), to: outDir.appendingPathComponent(String(format: "meo-%02d.jpg", tip.id)))
        }
    }
    if only != "tips" {
        let features = try! JSONDecoder().decode([Feature].self, from: Data(contentsOf: social.appendingPathComponent("features.json")))
        for f in features {
            let screens = f.screens.map { NSImage(contentsOf: social.appendingPathComponent("screens/\($0).jpg"))! }
            saveJPEG(FeatureCard(feature: f, icon: icon, screens: screens),
                     to: outDir.appendingPathComponent(String(format: "tinh-nang-%02d.jpg", f.id)))
        }
    }
}
