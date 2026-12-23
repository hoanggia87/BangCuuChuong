// Ảnh "Ủng hộ tác giả" 1080×1350 theo phong cách app: mã VietQR (Vietcombank) có sẵn nội dung chuyển khoản.
// Dùng trên trang web và fanpage (không dùng trong app: Apple chỉ cho ủng hộ qua mua hàng trong ứng dụng).
// Chạy: swift social/donate_qr.swift  → docs/ung-ho/qr.png (đã tự đọc lại mã QR để kiểm tra)
import SwiftUI
import AppKit
import ImageIO
import CoreImage

let bankBIN = "970436", account = "0371000404348", holder = "TRAN HOANG GIA", memo = "UNG HO CUU CHUONG VUI"

/// Chuỗi VietQR (chuẩn EMVCo) chuyển tới tài khoản, kèm nội dung chuyển khoản.
func vietQR() -> String {
    func f(_ id: String, _ v: String) -> String { id + String(format: "%02d", v.count) + v }
    let beneficiary = f("00", "A000000727") + f("01", f("00", bankBIN) + f("01", account)) + f("02", "QRIBFTTA")
    var s = f("00", "01") + f("01", "11") + f("38", beneficiary) + f("53", "704") + f("58", "VN") + f("62", f("08", memo)) + "6304"
    var crc: UInt16 = 0xFFFF   // CRC-16/CCITT-FALSE
    for b in s.utf8 { crc ^= UInt16(b) << 8; for _ in 0..<8 { crc = crc & 0x8000 != 0 ? (crc << 1) ^ 0x1021 : crc << 1 } }
    s += String(format: "%04X", crc)
    return s
}

func qrImage(_ text: String) -> CGImage {
    let f = CIFilter(name: "CIQRCodeGenerator")!
    f.setValue(Data(text.utf8), forKey: "inputMessage")
    f.setValue("H", forKey: "inputCorrectionLevel")   // mức H để đặt được biểu tượng ở giữa
    let out = f.outputImage!.transformed(by: CGAffineTransform(scaleX: 16, y: 16))
    return CIContext().createCGImage(out, from: out.extent)!
}

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
let sun = hex(0xF9B442), sunLight = hex(0xFCC86A), cream = hex(0xFFF8EC), ink = hex(0x262B28), green = hex(0x2F8F68), titleGreen = hex(0x2B6E4E)
func rounded(_ s: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: s, weight: w, design: .rounded) }

struct Outlined: View {
    let text: String; let size: CGFloat; var color = titleGreen; var stroke: CGFloat = 5
    var body: some View {
        let k = stroke, d = stroke * 0.8
        let o: [CGSize] = [.init(width: -k, height: 0), .init(width: k, height: 0), .init(width: 0, height: -k), .init(width: 0, height: k),
                           .init(width: -d, height: -d), .init(width: d, height: -d), .init(width: -d, height: d), .init(width: d, height: d)]
        ZStack { ForEach(o.indices, id: \.self) { Text(text).foregroundStyle(.white).offset(o[$0]) }; Text(text).foregroundStyle(color) }
            .font(rounded(size, .black)).multilineTextAlignment(.center)
    }
}

/// Khối "dày" giống nút trong app: viền mực + bóng lệch xuống dưới.
struct Chunky<Content: View>: View {
    var fill = cream; var radius: CGFloat = 40; var depth: CGFloat = 10
    @ViewBuilder let content: Content
    var body: some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(ink, lineWidth: 5))
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(ink).offset(y: depth))
    }
}

struct Card: View {
    let qr: CGImage; let icon: NSImage
    var body: some View {
        ZStack {
            sun
            Circle().fill(sunLight).frame(width: 760).position(x: 1010, y: 40)
            Circle().fill(sunLight.opacity(0.8)).frame(width: 640).position(x: 40, y: 1330)

            VStack(spacing: 26) {
                HStack(spacing: 22) {
                    Image(nsImage: icon).resizable().frame(width: 104, height: 104)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(ink, lineWidth: 4))
                    VStack(alignment: .leading, spacing: 0) {
                        Outlined(text: "Ủng hộ tác giả", size: 66)
                        Outlined(text: "Cửu Chương Vui", size: 38, color: ink, stroke: 4)
                    }
                }
                Text("App miễn phí, không quảng cáo. Nếu app giúp ích cho con,\nba mẹ mời tác giả một ly cà phê nhé!")
                    .font(rounded(29, .bold)).foregroundStyle(ink).multilineTextAlignment(.center).lineSpacing(4)

                Chunky {
                    VStack(spacing: 18) {
                        ZStack {
                            Image(decorative: qr, scale: 1).interpolation(.none).resizable().frame(width: 560, height: 560)
                            Image(nsImage: icon).resizable().frame(width: 112, height: 112)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .padding(9).background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white))
                        }
                        .padding(18).background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.white))
                        Text("Quét bằng app ngân hàng bất kỳ (VietQR)").font(rounded(26, .heavy)).foregroundStyle(green)
                        VStack(spacing: 4) {
                            Text(holder).font(rounded(32, .black)).foregroundStyle(ink)
                            Text("Vietcombank · \(account)").font(rounded(28, .bold)).foregroundStyle(ink)
                            Text("Nội dung: \(memo)").font(rounded(22, .semibold)).foregroundStyle(ink.opacity(0.65))
                        }
                    }
                    .padding(.horizontal, 44).padding(.vertical, 30)
                }

                Text("Cảm ơn ba mẹ rất nhiều!").font(rounded(32, .black)).foregroundStyle(titleGreen)
            }
            .padding(.bottom, 8)
        }
        .frame(width: 1080, height: 1350)
    }
}

MainActor.assumeIsolated {
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
    let payload = vietQR()
    let icon = NSImage(contentsOf: root.appendingPathComponent("docs/fanpage/avatar.png"))!
    let r = ImageRenderer(content: Card(qr: qrImage(payload), icon: icon)); r.scale = 1
    let img = r.cgImage!
    let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let url = root.appendingPathComponent("docs/ung-ho/qr.png")
    let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
    let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])!
    let found = detector.features(in: CIImage(cgImage: ctx.makeImage()!)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    print("wrote", url.path, "\(img.width)×\(img.height)")
    print("payload:", payload)
    print("QR đọc được:", found == [payload] ? "ĐÚNG" : "SAI \(found)")
}
