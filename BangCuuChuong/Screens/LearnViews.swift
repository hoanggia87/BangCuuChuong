import SwiftUI

struct LearnListView: View {
    @Environment(ProgressStore.self) private var progress
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 3)

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollView {
                VStack(spacing: 18) {
                    TitleText(text: "Hôm nay học bảng nào?", size: 26)
                        .padding(.top, 8)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Fact.tables, id: \.self) { n in
                            NavigationLink(value: Route.table(n)) {
                                TableCard(table: n, stars: progress.stars(for: n))
                            }
                            .buttonStyle(ChunkyButtonStyle.plain)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .kidNavTitle("Học bảng")
    }
}

private struct TableCard: View {
    let table: Int
    let stars: Int

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text("×").foregroundStyle(Theme.green)
                Text("\(table)").foregroundStyle(Theme.ink)
            }
            .font(.kid(38, .black))
            Text("Bảng \(table)")
                .font(.kid(15, .bold))
                .foregroundStyle(Theme.inkSoft)
            StarsView(count: stars, size: 13)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct TableDetailView: View {
    let table: Int
    @Environment(ProgressStore.self) private var progress
    @State private var hideAnswers = false
    @State private var revealed: Set<Int> = []
    @State private var expanded: Int?
    @State private var reading: Int?
    @State private var isReading = false
    @State private var readTask: Task<Void, Never>?
    @State private var demoTouch: Int?

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 12) {
                        header
                        controls
                        ForEach(Fact.multipliers, id: \.self) { m in
                            FactRow(table: table,
                                    multiplier: m,
                                    hidden: hideAnswers && !revealed.contains(m),
                                    expanded: expanded == m,
                                    highlighted: reading == m,
                                    touched: demoTouch == m)
                                .id(m)
                                .contentShape(Rectangle())
                                .onTapGesture { tap(m) }
                        }
                        NavigationLink(value: Route.practice(preset: table)) {
                            Text("Luyện bảng \(table)")
                                .font(.kid(24, .black))
                                .padding(.vertical, 16)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChunkyButtonStyle.accent)
                        .padding(.top, 8)
                    }
                    .padding(20)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: reading) { _, row in
                    if let row { withAnimation { proxy.scrollTo(row, anchor: .center) } }
                }
                #if DEBUG
                .onChange(of: expanded) { _, row in
                    // Chỉ khi quay video demo: cuộn để thấy trọn phần giải thích
                    if let row, ProcessInfo.processInfo.arguments.contains("-demoTaps") {
                        withAnimation(.easeInOut(duration: 0.5)) { proxy.scrollTo(row, anchor: .top) }
                    }
                }
                #endif
            }
        }
        .kidNavTitle("Bảng nhân \(table)")
        .onDisappear { stopReading() }
        #if DEBUG
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-demoTaps"), i + 1 < args.count {
                // Quay video demo: tự chạm lần lượt các dòng, mỗi dòng giữ ~4 giây
                let rows = args[i + 1].split(separator: ",").compactMap { Int($0) }
                Task {
                    try? await Task.sleep(for: .milliseconds(2200))
                    for m in rows {
                        withAnimation(.easeOut(duration: 0.15)) { demoTouch = m }
                        try? await Task.sleep(for: .milliseconds(250))
                        tap(m)
                        try? await Task.sleep(for: .milliseconds(350))
                        withAnimation(.easeOut(duration: 0.3)) { demoTouch = nil }
                        try? await Task.sleep(for: .milliseconds(3900))
                    }
                }
            }
            if let i = args.firstIndex(of: "-demoReveal"), i + 1 < args.count {
                // Quay video: che kết quả rồi chạm lật từng dòng, có giọng đọc
                let rows = args[i + 1].split(separator: ",").compactMap { Int($0) }
                Task {
                    try? await Task.sleep(for: .milliseconds(2400))
                    for m in rows {
                        withAnimation(.easeOut(duration: 0.15)) { demoTouch = m }
                        try? await Task.sleep(for: .milliseconds(250))
                        SoundFX.shared.play(.tap)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { _ = revealed.insert(m) }
                        Speaker.shared.speak(Fact(table: table, multiplier: m).spoken)
                        try? await Task.sleep(for: .milliseconds(300))
                        withAnimation(.easeOut(duration: 0.3)) { demoTouch = nil }
                        try? await Task.sleep(for: .milliseconds(1250))
                    }
                }
            }
            if args.contains("-readAll") {
                Task {
                    try? await Task.sleep(for: .milliseconds(2000))
                    readAll()
                }
            }
            if args.contains("-hideAnswers") {
                hideAnswers = true
                revealed = args.contains("-demoReveal") ? [] : [1, 2, 3]
            }
            if let i = args.firstIndex(of: "-expand"), i + 1 < args.count, let m = Int(args[i + 1]) {
                revealed.insert(m)
                expanded = m
            }
        }
        #endif
    }

    private var header: some View {
        Panel(padding: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bảng nhân \(table)").font(.kid(28, .black)).foregroundStyle(Theme.ink)
                    Text("Chạm vào từng dòng để nghe và xem giải thích")
                        .font(.kid(14, .semibold))
                        .foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 8)
                StarsView(count: progress.stars(for: table), size: 18)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                SoundFX.shared.play(.tap)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    hideAnswers.toggle()
                    revealed = []
                    expanded = nil
                }
            } label: {
                Text(hideAnswers ? "Hiện kết quả" : "Che kết quả")
                    .font(.kid(17, .bold))
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(color: Theme.cream, textColor: Theme.ink, edgeColor: Theme.ink,
                                           stroke: Theme.ink, capsule: true, depth: 4))

            Button {
                isReading ? stopReading() : readAll()
            } label: {
                Text(isReading ? "Dừng đọc" : "Đọc cả bảng")
                    .font(.kid(17, .bold))
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(capsule: true, depth: 4))
        }
    }

    private func tap(_ m: Int) {
        stopReading()
        SoundFX.shared.play(.tap)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            revealed.insert(m)
            expanded = expanded == m ? nil : m
        }
        Speaker.shared.speak(Fact(table: table, multiplier: m).spoken)
    }

    private func readAll() {
        stopReading()
        isReading = true
        withAnimation { expanded = nil }
        readTask = Task {
            for m in Fact.multipliers {
                if Task.isCancelled { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    reading = m
                    revealed.insert(m)
                }
                await Speaker.shared.speakAndWait(Fact(table: table, multiplier: m).spoken)
                try? await Task.sleep(for: .milliseconds(250))
            }
            if Task.isCancelled { return }
            withAnimation { reading = nil }
            isReading = false
            readTask = nil
        }
    }

    private func stopReading() {
        readTask?.cancel()
        readTask = nil
        Speaker.shared.stop()
        withAnimation { reading = nil }
        isReading = false
    }
}

private struct FactRow: View {
    let table: Int
    let multiplier: Int
    let hidden: Bool
    let expanded: Bool
    let highlighted: Bool
    var touched = false

    var body: some View {
        let active = highlighted || expanded
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                Text("\(table)").frame(width: 34)
                Text("×").foregroundStyle(Theme.green).frame(width: 34)
                Text("\(multiplier)").frame(width: 50)
                Text("=").foregroundStyle(Theme.green).frame(width: 34)
                Text(hidden ? "?" : "\(table * multiplier)")
                    .foregroundStyle(hidden ? Theme.ochre : Theme.ink)
                    .frame(width: 78, height: 46)
                    .background(RoundedRectangle(cornerRadius: 12).fill(hidden ? Theme.orangeSoft.opacity(0.5) : Theme.greenSoft))
                    .overlay {
                        if hidden {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.ochre, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        }
                    }
                    .contentTransition(.numericText())
                Spacer(minLength: 0)
            }
            .font(.kid(30, .black))
            .monospacedDigit()
            .foregroundStyle(Theme.ink)

            if expanded {
                ExplainView(table: table, multiplier: multiplier)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(active ? .white : Theme.cream))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(active ? Theme.green : Theme.ink, lineWidth: active ? 3.5 : 2)
        )
        .scaleEffect(highlighted ? 1.03 : 1)
        .overlay(alignment: .topTrailing) {
            if touched {
                // Vòng tròn chỉ chỗ chạm (chỉ dùng khi quay video demo)
                Circle().fill(.white.opacity(0.55))
                    .overlay(Circle().stroke(Theme.ink.opacity(0.6), lineWidth: 3))
                    .frame(width: 64, height: 64)
                    .offset(x: -70, y: 2)
                    .transition(.scale(scale: 1.6).combined(with: .opacity))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hidden ? "\(table) nhân \(multiplier) bằng mấy" : Fact(table: table, multiplier: multiplier).spoken)
        .accessibilityAddTraits(.isButton)
    }
}

/// "5 × 3 nghĩa là 5 được lấy 3 lần" + hình chấm tròn.
private struct ExplainView: View {
    let table: Int
    let multiplier: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(table) được lấy \(multiplier) lần:")
                .font(.kid(16, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Text(Array(repeating: "\(table)", count: multiplier).joined(separator: " + ") + " = \(table * multiplier)")
                .font(.kid(19, .heavy))
                .foregroundStyle(Theme.green)
                .fixedSize(horizontal: false, vertical: true)
            DotGroups(table: table, times: multiplier, dot: 15)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cream))
    }
}
