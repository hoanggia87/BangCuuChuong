// Vẽ icon 1024×1024 (không kênh alpha, đúng yêu cầu App Store).
// Chạy: swift scripts/make_icon.swift BangCuuChuong/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import SwiftUI
import AppKit
import ImageIO

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}

struct Icon: View {
    let ink = hex(0x262B28)
    let green = hex(0x2F8F68)

    var body: some View {
        ZStack {
            hex(0xF9B442)
            Circle().fill(hex(0xFCC86A)).frame(width: 900).offset(x: 420, y: -430)
            Circle().fill(hex(0xFCC86A).opacity(0.7)).frame(width: 700).offset(x: -470, y: 470)

            ZStack {
                RoundedRectangle(cornerRadius: 110, style: .continuous)
                    .fill(hex(0xFFF8EC))
                RoundedRectangle(cornerRadius: 110, style: .continuous)
                    .stroke(ink, lineWidth: 22)
                HStack(spacing: 18) {
                    Text("2").foregroundStyle(ink)
                    Text("×").foregroundStyle(green)
                    Text("3").foregroundStyle(ink)
                }
                .font(.system(size: 310, weight: .black, design: .rounded))
            }
            .frame(width: 780, height: 560)
            .rotationEffect(.degrees(-5))
        }
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Icon())
    renderer.scale = 1
    guard let image = renderer.cgImage else { fatalError("render failed") }
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    let url = URL(fileURLWithPath: CommandLine.arguments[1])
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("write failed") }
    print("wrote \(url.path)")
}
