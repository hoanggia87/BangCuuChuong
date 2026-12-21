import SwiftUI

/// Một lượt thi tính giờ cho một bảng nhân: 10 phép xáo trộn, tự bấm số, sai phải làm lại.
struct ChallengeView: View {
    let table: Int
    var onShowRanking: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(ChallengeStore.self) private var records
    @Environment(ProgressStore.self) private var progress

    private enum Stage: Equatable { case ready, countdown(Int), playing, done }
    private enum Submit: Equatable { case idle, sending, sent, notSignedIn, failed }

    @State private var stage: Stage = .ready
    @State private var session: PracticeSession?
    @State private var outcome: ChallengeBook.Outcome?
    @State private var submit: Submit = .idle
    @State private var shakes = 0
    @State private var confetti = 0
    @State private var countdownTask: Task<Void, Never>?

    private var gameCenter: GameCenter { .shared }

    static func settings(for table: Int) -> PracticeSettings {
        var s = PracticeSettings()
        s.tables = [table]
        s.order = .random
        s.length = .allOnce
        s.kind = .product
        s.answerMode = .keypad
        s.secondsPerQuestion = 0
        s.tryUntilCorrect = true
        s.retryWrong = false
        s.readAloud = false
        return s
    }

    var body: some View {
        ZStack {
            PlayfulBackground()
            switch stage {
            case .ready: ready
            case .countdown(let n): countdown(n)
            case .playing: if let session { playing(session) }
            case .done: if let outcome { done(outcome) }
            }
            ConfettiView(trigger: confetti).ignoresSafeArea()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: stage)
        .onAppear {
            gameCenter.signIn()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoChallengeDone") { showDemoDone() }
            if ProcessInfo.processInfo.arguments.contains("-challengeStart") { startCountdown() }
            #endif
        }
        .onDisappear { countdownTask?.cancel() }
    }

    // MARK: - Trước khi thi

    private var ready: some View {
        VStack(spacing: 18) {
            closeBar
            Spacer(minLength: 0)
            TitleText(text: "Thi bảng \(table)", size: 46)
            Panel(padding: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Luật thi").font(.kid(20, .black)).foregroundStyle(Theme.ink)
                    rule("10 phép của bảng \(table), thứ tự xáo trộn")
                    rule("Tự bấm số rồi nhấn ✓")
                    rule("Sai thì làm lại, đồng hồ vẫn chạy")
                    rule("Đồng hồ dừng khi xong câu cuối. Ai nhanh nhất đứng đầu!")
                }
            }
            HStack(spacing: 12) {
                statTile("Kỷ lục", records.best(table).map(RaceTime.format) ?? "Chưa có")
                statTile("Tuần này", records.weekBest(table).map(RaceTime.format) ?? "Chưa có")
            }
            Spacer(minLength: 0)
            Button(action: startCountdown) {
                Text("Bắt đầu").font(.kid(28, .black)).padding(.vertical, 16).frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle.primary)
        }
        .padding(20)
        .frame(maxWidth: 560)
    }

    private func rule(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(Theme.green).frame(width: 10, height: 10).padding(.top, 7)
            Text(text).font(.kid(17, .bold)).foregroundStyle(Theme.ink)
        }
    }

    private func statTile(_ label: String, _ value: String) -> some View {
        Panel(padding: 14) {
            VStack(spacing: 2) {
                Text(value).font(.kid(22, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                Text(label).font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var closeBar: some View {
        HStack {
            Button {
                SoundFX.shared.play(.tap)
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .heavy)).foregroundStyle(Theme.ink)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Theme.cream))
                    .overlay(Circle().stroke(Theme.ink, lineWidth: 2))
            }
            .accessibilityLabel("Đóng")
            Spacer()
        }
    }

    // MARK: - Đếm ngược

    private func countdown(_ n: Int) -> some View {
        Text("\(n)")
            .font(.kid(180, .black))
            .foregroundStyle(Theme.titleGreen)
            .shadow(color: .white, radius: 0, x: 4, y: 4)
            .id(n)
            .transition(.scale(scale: 1.6).combined(with: .opacity))
    }

    private func startCountdown() {
        SoundFX.shared.play(.tap)
        outcome = nil
        submit = .idle
        countdownTask?.cancel()
        countdownTask = Task {
            for n in [3, 2, 1] {
                stage = .countdown(n)
                SoundFX.shared.play(.tap)
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            let newSession = PracticeSession(settings: Self.settings(for: table), advanceDelay: .milliseconds(250))
            newSession.onAnswer = { [progress] fact, correct in progress.record(fact, correct: correct) }
            session = newSession
            stage = .playing
        }
    }

    // MARK: - Đang thi

    private func playing(_ session: PracticeSession) -> some View {
        GeometryReader { geo in
            let keyHeight = min(max(geo.size.height * 0.07, 56), 88)
            VStack(spacing: 14) {
                HStack {
                    Button {
                        SoundFX.shared.play(.tap)
                        countdownTask?.cancel()
                        session.finish()
                        stage = .ready
                    } label: {
                        Text("Dừng").font(.kid(16, .black)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(Capsule().fill(Theme.cream))
                            .overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
                    }
                    Spacer()
                    Pill(text: "Câu \(min(session.answeredCount + (session.phase == .asking && session.wrongTries == 0 ? 1 : 0), 10))/10")
                }
                TimelineView(.periodic(from: .now, by: 0.05)) { context in
                    let end = session.phase == .finished ? (session.lastCorrectAt ?? context.date) : context.date
                    Text(RaceTime.format(RaceTime.centiseconds(end.timeIntervalSince(session.startedAt))))
                        .font(.kid(40, .black)).monospacedDigit()
                        .foregroundStyle(Theme.ink)
                }
                Panel(padding: 18) {
                    VStack(spacing: 14) {
                        Text("Bảng nhân \(table)").font(.kid(16, .heavy)).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 0)
                        if let q = session.question {
                            Equation(question: q, phase: session.phase, typed: session.typed,
                                     fontSize: min(max((min(geo.size.width, 560) - 84) / 6, 34), 96))
                                .modifier(Shake(animatableData: CGFloat(shakes)))
                        }
                        Text(session.wrongTries > 0 && session.phase == .asking ? "Sai rồi, làm lại nhanh nào!" : " ")
                            .font(.kid(20, .heavy)).foregroundStyle(Theme.coral)
                        Spacer(minLength: 0)
                        NumberPad(canSubmit: !session.typed.isEmpty, keyHeight: keyHeight,
                                  onDigit: { session.typeDigit($0) },
                                  onBack: { session.backspace() },
                                  onOK: { session.submitTyped() })
                            .allowsHitTesting(session.phase == .asking)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding(16)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: session.phase) { _, phase in
            if phase == .correct { SoundFX.shared.play(.correct) }
            if phase == .finished { complete(session) }
        }
        .onChange(of: session.wrongTick) { _, _ in
            SoundFX.shared.play(.wrong)
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        }
    }

    // MARK: - Kết quả

    private func complete(_ session: PracticeSession) {
        guard stage == .playing, session.answeredCount >= 10, let end = session.lastCorrectAt else { return }
        let result = records.record(table: table, time: RaceTime.centiseconds(end.timeIntervalSince(session.startedAt)))
        outcome = result
        stage = .done
        SoundFX.shared.play(.fanfare)
        if result.isPersonalBest || result.isWeeklyBest { confetti += 1 }
        send(ChallengeStore.submissions(table: table, outcome: result))
    }

    private func send(_ entries: [(id: String, score: Int)]) {
        guard gameCenter.isSignedIn else {
            submit = .notSignedIn
            return
        }
        submit = .sending
        Task {
            do {
                try await gameCenter.submit(entries)
                submit = .sent
            } catch {
                submit = .failed
            }
        }
    }

    private func done(_ o: ChallengeBook.Outcome) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            TitleText(text: o.isPersonalBest ? "Kỷ lục mới!" : o.isWeeklyBest ? "Kỷ lục tuần!" : "Hoàn thành!", size: 40)
            Panel(padding: 22) {
                VStack(spacing: 10) {
                    Text("Bảng \(table)").font(.kid(18, .heavy)).foregroundStyle(Theme.inkSoft)
                    Text(RaceTime.format(o.time)).font(.kid(56, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                    if let previous = o.previousBest {
                        Text(o.isPersonalBest
                             ? "Nhanh hơn kỷ lục cũ \(RaceTime.format(previous - o.time))"
                             : "Kỷ lục của bạn: \(RaceTime.format(previous))")
                            .font(.kid(17, .bold)).foregroundStyle(o.isPersonalBest ? Theme.green : Theme.inkSoft)
                    }
                    Divider().padding(.vertical, 4)
                    Text(o.total.map { "Tổng 9 bảng: \(RaceTime.format($0))" }
                         ?? "Có kỷ lục \(records.book.completedTables)/9 bảng. Đủ 9 bảng để vào bảng tổng!")
                        .font(.kid(16, .bold)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                    Text(submitText).font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Button(action: startCountdown) {
                    Text("Thi lại").font(.kid(24, .black)).padding(.vertical, 14).frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle.primary)
                Button {
                    SoundFX.shared.play(.tap)
                    dismiss()
                    onShowRanking()
                } label: {
                    Text("Xem bảng xếp hạng").font(.kid(22, .black)).padding(.vertical, 14).frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle.accent)
                Button {
                    SoundFX.shared.play(.tap)
                    dismiss()
                } label: {
                    Text("Xong").font(.kid(22, .black)).padding(.vertical, 12).frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle.plain)
                if submit == .notSignedIn {
                    Button {
                        gameCenter.signIn()
                    } label: {
                        Text("Đăng nhập Game Center").font(.kid(20, .black)).padding(.vertical, 12).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChunkyButtonStyle.plain)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 560)
        .onChange(of: gameCenter.status) { _, status in
            if status == .signedIn, submit == .notSignedIn { send(records.allSubmissions()) }
        }
    }

    private var submitText: String {
        switch submit {
        case .idle, .sending: "Đang gửi lên bảng xếp hạng…"
        case .sent: "Đã gửi lên bảng xếp hạng Game Center."
        case .notSignedIn: "Đăng nhập Game Center để có tên trên bảng xếp hạng. Kỷ lục vẫn được lưu trên máy."
        case .failed: "Chưa gửi được (có thể do mạng). Kỷ lục vẫn được lưu và sẽ gửi lại lần sau."
        }
    }

    #if DEBUG
    private func showDemoDone() {
        outcome = ChallengeBook.Outcome(time: 1234, previousBest: 1371, isPersonalBest: true, isWeeklyBest: true, total: nil, weeklyTotal: nil)
        submit = .sent
        stage = .done
    }
    #endif
}
