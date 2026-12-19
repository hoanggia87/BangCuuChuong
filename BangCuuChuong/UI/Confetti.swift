import SwiftUI

/// Pháo giấy: mỗi lần `trigger` đổi giá trị thì bắn một đợt.
struct ConfettiView: View {
    let trigger: Int
    @State private var bursts: [Burst] = []

    private struct Piece {
        var x: Double
        var vx: Double
        var vy: Double
        var spin: Double
        var size: Double
        var color: Color
        var round: Bool
    }

    private struct Burst: Identifiable {
        let id = UUID()
        let start: Date
        let pieces: [Piece]
    }

    var body: some View {
        TimelineView(.animation(paused: bursts.isEmpty)) { timeline in
            Canvas { context, size in
                let now = timeline.date
                for burst in bursts {
                    let t = now.timeIntervalSince(burst.start)
                    guard t >= 0, t < 2.4 else { continue }
                    let fade = t > 1.8 ? max(0, 1 - (t - 1.8) / 0.6) : 1
                    for p in burst.pieces {
                        var c = context
                        c.opacity = fade
                        c.translateBy(x: p.x * size.width + p.vx * t,
                                      y: size.height * 0.35 + p.vy * t + 700 * t * t)
                        c.rotate(by: .radians(p.spin * t))
                        let rect = CGRect(x: -p.size / 2, y: -p.size / 3, width: p.size, height: p.size * 0.66)
                        c.fill(p.round ? Path(ellipseIn: rect) : Path(rect), with: .color(p.color))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in spawn() }
    }

    private func spawn() {
        let colors = [Theme.green, Theme.orange, Theme.gold, Theme.coral, Theme.cream]
        let pieces = (0..<90).map { _ in
            Piece(x: .random(in: 0.2...0.8),
                  vx: .random(in: -260...260),
                  vy: .random(in: -900 ... -350),
                  spin: .random(in: -8...8),
                  size: .random(in: 9...16),
                  color: colors.randomElement() ?? Theme.gold,
                  round: .random())
        }
        let burst = Burst(start: .now, pieces: pieces)
        bursts.append(burst)
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            bursts.removeAll { $0.id == burst.id }
        }
    }
}
