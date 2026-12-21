// Ảnh đại diện fanpage 1080×1080, an toàn khi Facebook cắt tròn. Chạy: swift social/fanpage_avatar.swift
import SwiftUI
import AppKit
import ImageIO

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
let ink = hex(0x262B28)

struct Avatar: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [hex(0xFBC25A), hex(0xF5A33A)], startPoint: .top, endPoint: .bottom)
            Circle().fill(hex(0xFCD27F).opacity(0.7)).frame(width: 620).offset(x: 330, y: -360)
            ZStack {
                RoundedRectangle(cornerRadius: 96, style: .continuous).fill(ink.opacity(0.22)).offset(x: 16, y: 20)
                RoundedRectangle(cornerRadius: 96, style: .continuous).fill(hex(0xFFF8EC))
                RoundedRectangle(cornerRadius: 96, style: .continuous).stroke(ink, lineWidth: 24)
                HStack(spacing: 12) {
                    Text("2").foregroundStyle(ink)
                    Text("×").foregroundStyle(hex(0x2F8F68))
                    Text("3").foregroundStyle(ink)
                }
                .font(.system(size: 296, weight: .black, design: .rounded))
                .offset(y: -6)
            }
            .frame(width: 720, height: 490)
            .rotationEffect(.degrees(-4))
        }
        .frame(width: 1080, height: 1080)
    }
}

/// Bản xem trước: cắt tròn giống Facebook.
struct Preview: View {
    var body: some View {
        ZStack {
            hex(0x242526)
            Avatar().clipShape(Circle()).frame(width: 1080, height: 1080).scaleEffect(0.5)
        }
        .frame(width: 600, height: 600)
    }
}

@MainActor func save<V: View>(_ view: V, _ path: String, png: Bool) {
    let r = ImageRenderer(content: view); r.scale = 1
    let img = r.cgImage!
    let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, (png ? "public.png" : "public.jpeg") as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
    print("wrote", path)
}

MainActor.assumeIsolated {
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent().path
    save(Avatar(), root + "/docs/fanpage/avatar.png", png: true)
    save(Preview(), CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/avatar-preview.png", png: true)
}
