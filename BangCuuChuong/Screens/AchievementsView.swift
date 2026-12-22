import SwiftUI

struct AchievementsView: View {
    @Environment(ProgressStore.self) private var progress
    @State private var confirmReset = false

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        summaryTile(value: "\(progress.totalStars)/27", label: "sao")
                        summaryTile(value: "\(progress.masteredCount)/90", label: "phép đã thuộc")
                    }

                    Panel(padding: 12) {
                        VStack(spacing: 5) {
                            HStack(spacing: 4) {
                                Text("").frame(width: 26)
                                ForEach(Fact.multipliers, id: \.self) { m in
                                    Text("×\(m)")
                                        .font(.kid(11, .bold))
                                        .foregroundStyle(Theme.inkSoft)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            ForEach(Fact.tables, id: \.self) { t in
                                HStack(spacing: 4) {
                                    Text("\(t)")
                                        .font(.kid(16, .black))
                                        .foregroundStyle(Theme.ink)
                                        .frame(width: 26)
                                    ForEach(Fact.multipliers, id: \.self) { m in
                                        cell(Fact(table: t, multiplier: m))
                                    }
                                }
                            }
                        }
                    }

                    legend

                    Button {
                        confirmReset = true
                    } label: {
                        Text("Xoá thành tích để học lại từ đầu")
                            .font(.kid(15, .semibold))
                            .foregroundStyle(Theme.ink.opacity(0.7))
                            .underline()
                    }
                    .padding(.top, 8)
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .kidNavTitle("Thành tích")
        #if DEBUG
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-animateProgress") else { return }
            // Quay video: 90 ô đổi màu dần từ "chưa học" tới "thuộc rồi"
            progress.demoClear()
            Task {
                try? await Task.sleep(for: .milliseconds(1500))
                for pass in 1...3 {
                    for t in Fact.tables {
                        withAnimation(.easeOut(duration: 0.25)) {
                            for m in Fact.multipliers where ProgressStore.demoLevel(table: t, multiplier: m) >= pass {
                                progress.demoSet(Fact(table: t, multiplier: m), level: pass)
                            }
                        }
                        try? await Task.sleep(for: .milliseconds(260))
                    }
                }
            }
        }
        #endif
        .confirmationDialog("Xoá hết thành tích?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Xoá hết", role: .destructive) { progress.reset() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Toàn bộ sao và tiến độ học sẽ về 0.")
        }
    }

    private static func fill(for level: Int) -> Color {
        switch level {
        case 0: Theme.creamDark
        case 1: Theme.orangeSoft
        case 2: Theme.orange
        default: Theme.green
        }
    }

    private func cell(_ fact: Fact) -> some View {
        let level = progress.level(fact)
        return Text("\(fact.product)")
            .font(.kid(12, .bold))
            .minimumScaleFactor(0.7)
            .foregroundStyle(level >= 2 ? .white : Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Self.fill(for: level)))
            .accessibilityLabel("\(fact.table) nhân \(fact.multiplier), mức \(level) trên 3")
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(Self.fill(for: 0), "Chưa học")
            legendItem(Self.fill(for: 1), "Đang học")
            legendItem(Self.fill(for: 2), "Khá")
            legendItem(Self.fill(for: 3), "Thuộc rồi")
        }
        .font(.kid(13, .bold))
        .foregroundStyle(Theme.ink)
    }

    private func legendItem(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 4).fill(color).frame(width: 16, height: 16)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.ink.opacity(0.3), lineWidth: 1))
            Text(title)
        }
    }

    private func summaryTile(value: String, label: String) -> some View {
        Panel(padding: 14) {
            VStack(spacing: 2) {
                Text(value).font(.kid(30, .black)).foregroundStyle(Theme.ink)
                Text(label).font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
