// Ảnh bìa fanpage 1640×624 (nội dung chính đặt giữa để không bị cắt trên điện thoại).
// Chạy: swift social/fanpage_assets.swift
import SwiftUI
import AppKit
import ImageIO

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
let sun = hex(0xF9B442), sunLight = hex(0xFCC86A), cream = hex(0xFFF8EC), ink = hex(0x262B28), green = hex(0x2F8F68), titleGreen = hex(0x2B6E4E)
func rounded(_ s: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: s, weight: w, design: .rounded) }

struct Outlined: View {
    let text: String; let size: CGFloat; var color = titleGreen
    var body: some View {
        let o: [CGSize] = [.init(width: -5, height: 0), .init(width: 5, height: 0), .init(width: 0, height: -5), .init(width: 0, height: 5),
                           .init(width: -4, height: -4), .init(width: 4, height: -4), .init(width: -4, height: 4), .init(width: 4, height: 4)]
        ZStack { ForEach(o.indices, id: \.self) { Text(text).foregroundStyle(.white).offset(o[$0]) }; Text(text).foregroundStyle(color) }
            .font(rounded(size, .black))
    }
}

struct Phone: View {
    let image: NSImage
    var body: some View {
        Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).frame(width: 210)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .padding(8).background(RoundedRectangle(cornerRadius: 38, style: .continuous).fill(ink))
    }
}

struct Cover: View {
    let shots: [NSImage]
    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 760).offset(x: 640, y: -330)
            Circle().fill(sunLight.opacity(0.8)).frame(width: 620).offset(x: -700, y: 330)
            Phone(image: shots[0]).rotationEffect(.degrees(-8)).offset(x: -600, y: 150)
            Phone(image: shots[1]).rotationEffect(.degrees(7)).offset(x: 600, y: 160)
            VStack(spacing: 18) {
                Outlined(text: "Cửu Chương Vui", size: 112)
                Outlined(text: "Mỗi ngày một mẹo nhớ bảng cửu chương", size: 46, color: ink)
                HStack(spacing: 14) {
                    ForEach(["Miễn phí", "Không quảng cáo", "iPhone & iPad"], id: \.self) { t in
                        Text(t).font(rounded(28, .heavy)).foregroundStyle(ink)
                            .padding(.horizontal, 22).padding(.vertical, 10)
                            .background(Capsule().fill(cream)).overlay(Capsule().stroke(ink, lineWidth: 3))
                    }
                }
                .padding(.top, 6)
            }
        }
        .frame(width: 1640, height: 624)
        .clipped()
    }
}

MainActor.assumeIsolated {
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
    let shots = ["iphone-2", "iphone-4"].map { NSImage(contentsOf: root.appendingPathComponent("docs/img/\($0).jpg"))! }
    let r = ImageRenderer(content: Cover(shots: shots)); r.scale = 1
    let img = r.cgImage!
    let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let url = root.appendingPathComponent("docs/fanpage/cover.jpg")
    let d = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    CGImageDestinationFinalize(d)
    print("wrote", url.path)
}
