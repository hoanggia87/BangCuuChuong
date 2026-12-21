// Ảnh bìa fanpage 1640×624, có mã QR tải app. Chữ và mã QR nằm trong vùng giữa (x 265–1375)
// để không bị cắt khi Facebook hiển thị trên điện thoại; hai điện thoại minh hoạ ở hai rìa.
// Chạy: swift social/fanpage_assets.swift
import SwiftUI
import AppKit
import ImageIO
import CoreImage

let storeURL = "https://apps.apple.com/vn/app/id6849432709"

/// Mã QR (sắc nét, không nội suy).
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
    let qr: CGImage
    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 760).position(x: 1460, y: -20)
            Circle().fill(sunLight.opacity(0.8)).frame(width: 620).position(x: 120, y: 640)

            Phone(image: shots[0]).rotationEffect(.degrees(-8)).position(x: 150, y: 420)
            Phone(image: shots[1]).rotationEffect(.degrees(7)).position(x: 1525, y: 440)

            VStack(alignment: .leading, spacing: 16) {
                Outlined(text: "Cửu Chương Vui", size: 86)
                Outlined(text: "Mỗi ngày một mẹo nhớ\nbảng cửu chương", size: 44, color: ink)
                    .lineSpacing(-4)
                HStack(spacing: 12) {
                    ForEach(["Miễn phí", "Không quảng cáo", "iPhone & iPad"], id: \.self) { t in
                        Text(t).font(rounded(26, .heavy)).foregroundStyle(ink)
                            .padding(.horizontal, 20).padding(.vertical, 9)
                            .background(Capsule().fill(cream)).overlay(Capsule().stroke(ink, lineWidth: 3))
                    }
                }
                .padding(.top, 6)
            }
            .frame(width: 760, alignment: .leading)
            .position(x: 300 + 380, y: 312)

            VStack(spacing: 10) {
                Image(decorative: qr, scale: 1).interpolation(.none).resizable()
                    .frame(width: 214, height: 214)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
                Text("Quét để tải app").font(rounded(26, .black)).foregroundStyle(ink)
                Text("App Store · Miễn phí").font(rounded(19, .bold)).foregroundStyle(ink.opacity(0.7))
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 16)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 30, style: .continuous).fill(ink.opacity(0.18)).offset(x: 10, y: 12)
                    RoundedRectangle(cornerRadius: 30, style: .continuous).fill(cream)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(ink, lineWidth: 4))
            .rotationEffect(.degrees(2))
            .position(x: 1232, y: 312)
        }
        .frame(width: 1640, height: 624)
        .clipped()
    }
}

MainActor.assumeIsolated {
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
    let shots = ["iphone-2", "iphone-4"].map { NSImage(contentsOf: root.appendingPathComponent("docs/img/\($0).jpg"))! }
    let r = ImageRenderer(content: Cover(shots: shots, qr: qrImage(storeURL))); r.scale = 1
    let img = r.cgImage!
    let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let url = root.appendingPathComponent("docs/fanpage/cover.jpg")
    let d = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    CGImageDestinationFinalize(d)
    print("wrote", url.path)
    // Đọc lại mã QR trên chính ảnh bìa để chắc chắn quét được.
    let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])!
    let found = detector.features(in: CIImage(cgImage: ctx.makeImage()!)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    print("QR đọc được:", found, found == [storeURL] ? "ĐÚNG" : "SAI")
}
