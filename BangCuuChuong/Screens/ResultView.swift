import SwiftUI

struct ResultView: View {
    let session: PracticeSession
    let onClose: () -> Void
    @State private var shownStars = 0

    private var headline: String {
        switch session.stars {
        case 3: "Siêu sao cửu chương!"
        case 2: "Giỏi lắm!"
        case 1: "Cố lên, bạn làm được mà!"
        default: "Cùng luyện thêm nhé!"
        }
    }

    private var timeText: String {
        let secs = Int(session.duration)
        return String(format: "%d:%02d", secs / 60, secs % 60)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                TitleText(text: headline, size: 34)
                    .padding(.top, 36)

                Panel(padding: 20) {
                    VStack(spacing: 18) {
                        HStack(spacing: 14) {
                            ForEach(0..<3, id: \.self) { i in
                                Image(systemName: "star.fill")
                                    .font(.system(size: 50, weight: .bold))
                                    .foregroundStyle(i < shownStars ? Theme.gold : Theme.ink.opacity(0.1))
                                    .scaleEffect(i < shownStars ? 1 : 0.8)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(session.stars) sao")

                        HStack(spacing: 10) {
                            StatTile(value: "\(session.correctCount)/\(session.answeredCount)", label: "đúng ngay")
                            StatTile(value: "\(session.bestStreak)", label: "đúng liên tiếp")
                            StatTile(value: timeText, label: "thời gian")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                if !session.mistakes.isEmpty {
                    Panel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Cần ôn thêm").font(.kid(19, .black)).foregroundStyle(Theme.ink)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                                ForEach(session.mistakes) { f in
                                    Text("\(f.table) × \(f.multiplier) = \(f.product)")
                                        .font(.kid(17, .heavy))
                                        .foregroundStyle(Theme.ink)
                                        .padding(.vertical, 8)
                                        .frame(maxWidth: .infinity)
                                        .background(Capsule().fill(Theme.orangeSoft))
                                        .overlay(Capsule().stroke(Theme.orange, lineWidth: 2))
                                }
                            }
                        }
                    }
                }

                VStack(spacing: 12) {
                    if !session.mistakes.isEmpty {
                        bigButton("Luyện lại \(session.mistakes.count) câu sai", style: .accent) {
                            session.restart(facts: session.mistakes)
                        }
                    }
                    bigButton("Chơi lại", style: .primary) {
                        session.restart(facts: session.customFacts)
                    }
                    bigButton("Xong", style: .plain, action: onClose)
                }
                .padding(.top, 4)
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .task {
            for i in 0..<session.stars {
                try? await Task.sleep(for: .milliseconds(380))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { shownStars = i + 1 }
                SoundFX.shared.play(.tap)
            }
        }
    }

    private func bigButton(_ title: String, style: ChunkyButtonStyle, action: @escaping () -> Void) -> some View {
        Button {
            SoundFX.shared.play(.tap)
            action()
        } label: {
            Text(title)
                .font(.kid(23, .black))
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(style)
    }
}

private struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.kid(24, .black)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(.kid(13, .semibold)).foregroundStyle(Theme.inkSoft)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
        .accessibilityElement(children: .combine)
    }
}
