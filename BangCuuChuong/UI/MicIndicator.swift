import SwiftUI

/// Nút micro có hiệu ứng ghi âm: sóng lan toả liên tục và vầng sáng theo âm lượng giọng nói.
/// Vẽ bằng TimelineView nên luôn chuyển động khi đang nghe (không phụ thuộc vào lúc trạng thái đổi).
struct MicIndicator: View {
    let listening: Bool
    var size: CGFloat = 104
    var level: () -> Float = { 0 }

    var body: some View {
        TimelineView(.animation(paused: !listening)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let lv = listening ? CGFloat(level()) : 0
            ZStack {
                if listening {
                    ForEach(0..<3, id: \.self) { i in
                        let p = (t * 0.7 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(Theme.orange.opacity(0.6 * (1 - p)), lineWidth: 4)
                            .frame(width: size * (1 + 0.85 * p), height: size * (1 + 0.85 * p))
                    }
                    Circle()
                        .fill(Theme.orange.opacity(0.25))
                        .frame(width: size * (1.06 + 0.55 * lv), height: size * (1.06 + 0.55 * lv))
                }
                Circle()
                    .fill(listening ? Theme.orange : Theme.green)
                    .frame(width: size, height: size)
                    .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.outline))
                    .scaleEffect(1 + 0.08 * lv)
                Image(systemName: "mic.fill")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(1 + 0.08 * lv)
            }
            .frame(width: size * 1.9, height: size * 1.9)
        }
        .accessibilityHidden(true)
    }
}

/// Các cột sóng âm nhảy theo giọng nói.
struct LevelBars: View {
    let listening: Bool
    var level: () -> Float = { 0 }

    var body: some View {
        TimelineView(.animation(paused: !listening)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let lv = listening ? CGFloat(level()) : 0
            HStack(alignment: .center, spacing: 5) {
                ForEach(0..<9, id: \.self) { i in
                    let wave = 0.35 + 0.65 * abs(sin(t * 9 + Double(i) * 0.9))
                    Capsule()
                        .fill(listening ? Theme.green : Theme.ink.opacity(0.2))
                        .frame(width: 6, height: 6 + 30 * lv * wave)
                }
            }
            .frame(height: 38)
        }
        .accessibilityHidden(true)
    }
}

/// Chấm đỏ nhấp nháy + chữ, báo đang ghi âm.
struct RecordingLabel: View {
    let text: String
    let listening: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.05, paused: !listening)) { context in
            let blink = listening ? (sin(context.date.timeIntervalSinceReferenceDate * 5) > 0 ? 1.0 : 0.25) : 0
            HStack(spacing: 8) {
                Circle().fill(Theme.coral).frame(width: 12, height: 12).opacity(blink)
                Text(text).font(.kid(19, .heavy)).foregroundStyle(Theme.ink)
            }
        }
    }
}
