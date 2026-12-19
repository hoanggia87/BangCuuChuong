import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }

    func darker(_ amount: CGFloat = 0.15) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: h, saturation: min(1, s + 0.05), brightness: max(0, b - amount), opacity: a)
    }
}

extension Font {
    static func kid(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// Bảng màu phẳng, ấm: nền cam vàng, thẻ kem viền đậm, xanh lá làm màu chính.
enum Theme {
    static let sun = Color(hex: 0xF9B442)
    static let sunLight = Color(hex: 0xFCC86A)
    static let cream = Color(hex: 0xFFF8EC)
    static let creamDark = Color(hex: 0xF1E6D1)
    static let ink = Color(hex: 0x262B28)
    static let inkSoft = Color(hex: 0x262B28).opacity(0.6)
    static let green = Color(hex: 0x2F8F68)
    static let greenDark = Color(hex: 0x226F50)
    static let greenSoft = Color(hex: 0xDCEFE4)
    static let orange = Color(hex: 0xF39C2C)
    static let orangeDark = Color(hex: 0xC97A16)
    static let orangeSoft = Color(hex: 0xFCE3BD)
    static let ochre = Color(hex: 0xC08A2B)
    static let coral = Color(hex: 0xE4573D)
    static let coralSoft = Color(hex: 0xFADCD4)
    static let dotEmpty = Color(hex: 0xE4DFEA)
    static let gold = Color(hex: 0xF2A21B)
    static let titleGreen = Color(hex: 0x2B6E4E)

    static let good = green
    static let bad = coral
    static let outline: CGFloat = 2.5

    static let praises = ["Giỏi quá!", "Tuyệt vời!", "Đúng rồi!", "Xuất sắc!", "Chính xác!", "Hay lắm!"]
}

// MARK: - Nút

/// Nút phẳng có gờ dưới, lún xuống khi bấm.
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = Theme.green
    var textColor: Color = .white
    var edgeColor: Color?
    var stroke: Color? = nil
    var capsule = false
    var cornerRadius: CGFloat = 22
    var depth: CGFloat = 5
    @Environment(\.isEnabled) private var isEnabled

    static let primary = ChunkyButtonStyle()
    static let accent = ChunkyButtonStyle(color: Theme.orange, edgeColor: Theme.orangeDark)
    static let plain = ChunkyButtonStyle(color: Theme.cream, textColor: Theme.ink, edgeColor: Theme.ink, stroke: Theme.ink)

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = capsule ? AnyShape(Capsule()) : AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        configuration.label
            .foregroundStyle(textColor)
            .background(shape.fill(color))
            .overlay {
                if let stroke { shape.stroke(stroke, lineWidth: Theme.outline) }
            }
            .offset(y: pressed ? depth : 0)
            .background(shape.fill(edgeColor ?? color.darker()).offset(y: depth))
            .padding(.bottom, depth)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Nền & khung

struct PlayfulBackground: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Theme.sun
                Circle().fill(Theme.sunLight).frame(width: w * 0.9).position(x: w * 1.0, y: h * 0.12)
                Circle().fill(Theme.sunLight.opacity(0.7)).frame(width: w * 0.8).position(x: w * 0.02, y: h * 0.98)
                Circle()
                    .trim(from: 0.55, to: 0.95)
                    .stroke(.white.opacity(0.6), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 9]))
                    .frame(width: w * 1.1, height: w * 1.1)
                    .position(x: w * 0.05, y: h * 0.2)
            }
        }
        .ignoresSafeArea()
    }
}

/// Thẻ màu kem viền đậm.
struct Panel<Content: View>: View {
    var padding: CGFloat = 16
    var fill: Color = Theme.cream
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Theme.ink, lineWidth: Theme.outline))
    }
}

/// Chữ tiêu đề xanh đậm viền trắng.
struct TitleText: View {
    let text: String
    var size: CGFloat = 40
    var color: Color = Theme.titleGreen

    var body: some View {
        let offsets: [CGSize] = [
            .init(width: -2.5, height: 0), .init(width: 2.5, height: 0), .init(width: 0, height: -2.5), .init(width: 0, height: 2.5),
            .init(width: -1.8, height: -1.8), .init(width: 1.8, height: -1.8), .init(width: -1.8, height: 1.8), .init(width: 1.8, height: 1.8),
        ]
        ZStack {
            ForEach(offsets.indices, id: \.self) { i in
                Text(text).foregroundStyle(.white).offset(offsets[i])
            }
            Text(text).foregroundStyle(color)
        }
        .font(.kid(size, .black))
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

// MARK: - Thành phần nhỏ

struct StarsView: View {
    let count: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < count ? Theme.gold : Theme.ink.opacity(0.12))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) trên 3 sao")
    }
}

struct ProgressBar: View {
    var value: Double
    var color: Color = Theme.green
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.creamDark)
                Capsule().fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Nhãn nhỏ dạng viên: "Đúng 3".
struct Pill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.kid(16, .bold))
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.cream))
            .overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
    }
}

/// Minh hoạ phép nhân bằng chấm tròn: `times` hàng, mỗi hàng `table` chấm, xen kẽ xanh/cam.
struct DotGroups: View {
    let table: Int
    let times: Int
    var dot: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: dot * 0.4) {
            ForEach(0..<times, id: \.self) { row in
                HStack(spacing: dot * 0.35) {
                    ForEach(0..<table, id: \.self) { _ in
                        Circle()
                            .fill(row.isMultiple(of: 2) ? Theme.green : Theme.orange)
                            .frame(width: dot, height: dot)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct Shake: GeometryEffect {
    var amount: CGFloat = 14
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: amount * sin(animatableData * .pi * shakesPerUnit), y: 0))
    }
}

extension View {
    func kidNavTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title).font(.kid(21)).foregroundStyle(Theme.ink)
                }
            }
    }
}
