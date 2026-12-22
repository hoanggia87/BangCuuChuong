import SwiftUI

/// Cách trả lời khi thi. Hai cách dùng chung luật và chung bảng xếp hạng.
enum ChallengeMode: String, CaseIterable {
    case voice, keypad
}

enum ChallengeRules {
    static let questions = 10
    /// Báo "đúng" (chuông + đáp án xanh) bao lâu rồi mới sang câu kế.
    static let correctPause = Duration.milliseconds(600)
}

/// Một lượt thi tính giờ cho một bảng nhân: 10 phép xáo trộn, đề hiện trên màn hình (không đọc đề).
/// Trả lời bằng giọng nói hoặc bấm số. Đúng: chuông "đúng" rồi sang câu kế. Sai: báo sai, trả lời lại đến khi đúng.
/// Đồng hồ dừng khi trả lời đúng câu cuối; ai ít thời gian nhất đứng đầu.
struct ChallengeView: View {
    let table: Int
    var onShowRanking: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(ChallengeStore.self) private var records
    @Environment(ProgressStore.self) private var progress
    @AppStorage("challengeMode") private var modeRaw = ChallengeMode.voice.rawValue

    private enum Stage: Equatable { case ready, countdown(Int), playing, done }
    private enum Submit: Equatable { case idle, sending, sent, notSignedIn, failed }

    /// Kết quả câu vừa trả lời (hiện ngắn dưới đề).
    private struct LastAnswer: Equatable { let fact: Fact; let given: Int; let correct: Bool }
    private struct Run: Equatable { let time: Int; let wrong: Int }

    @State private var stage: Stage = .ready
    @State private var session: PracticeSession?
    @State private var outcome: ChallengeBook.Outcome?
    @State private var run: Run?
    @State private var lastAnswer: LastAnswer?
    @State private var submit: Submit = .idle
    @State private var shakes = 0
    @State private var wrongAttempts = 0
    @State private var confetti = 0
    @State private var countdownTask: Task<Void, Never>?
    @State private var voice = VoiceStream()

    private var gameCenter: GameCenter { .shared }
    private var mode: ChallengeMode { ChallengeMode(rawValue: modeRaw) ?? .voice }
    private var voiceSupported: Bool { VoiceAnswer.isSupported }

    static func settings(for table: Int, mode: ChallengeMode) -> PracticeSettings {
        var s = PracticeSettings()
        s.tables = [table]
        s.order = .random
        s.length = .allOnce
        s.kind = .product
        s.answerMode = mode == .voice ? .voice : .keypad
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
            case .done: if let outcome, let run { done(outcome, run) }
            }
            ConfettiView(trigger: confetti).ignoresSafeArea()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: stage)
        .onAppear {
            gameCenter.signIn()
            if !voiceSupported { modeRaw = ChallengeMode.keypad.rawValue }
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-keypad") { modeRaw = ChallengeMode.keypad.rawValue }
            if args.contains("-demoChallengeDone") { showDemoDone() }
            if args.contains("-challengeStart") { startCountdown() }
            startAutoplay()
            #endif
        }
        .onDisappear {
            countdownTask?.cancel()
            voice.stop()
            AppAudio.useMicrophone(false)
        }
    }

    // MARK: - Trước khi thi

    private var ready: some View {
        VStack(spacing: 16) {
            closeBar
            Spacer(minLength: 0)
            TitleText(text: "Thi bảng \(table)", size: 44)
            if voiceSupported {
                PillPicker(options: [(ChallengeMode.voice.rawValue, "Nói đáp án"), (ChallengeMode.keypad.rawValue, "Bấm số")],
                           selection: $modeRaw, columns: 2)
            }
            Panel(padding: 20) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("Luật thi").font(.kid(20, .black)).foregroundStyle(Theme.ink)
                    rule("10 phép của bảng \(table), thứ tự xáo trộn")
                    if mode == .voice {
                        rule("Nhìn đề và nói to kết quả, ví dụ \"năm mươi sáu\"")
                    } else {
                        rule("Bấm số rồi nhấn ✓")
                    }
                    rule("Đúng thì nghe chuông và sang câu kế tiếp")
                    rule(mode == .voice ? "Sai thì nói lại đến khi đúng, đồng hồ vẫn chạy" : "Sai thì bấm lại đến khi đúng, đồng hồ vẫn chạy")
                    rule("Ai xong 10 câu nhanh nhất đứng đầu!")
                }
            }
            Text("Khi đã đăng nhập Game Center, thời gian thi và biệt danh Game Center của bạn sẽ hiện trên bảng xếp hạng công khai.")
                .font(.kid(13, .semibold)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
            if mode == .voice && voice.isUnusable {
                Text(voice.state == .denied
                     ? "Chưa được dùng micro hoặc nhận dạng giọng nói. Bật trong Cài đặt → Cửu Chương Vui, hoặc chọn \"Bấm số\"."
                     : "Máy chưa nghe được tiếng Việt. Hãy chọn \"Bấm số\".")
                    .font(.kid(15, .bold)).foregroundStyle(Theme.coral)
                    .multilineTextAlignment(.center)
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
        VStack(spacing: 12) {
            Text("\(n)")
                .font(.kid(180, .black))
                .foregroundStyle(Theme.titleGreen)
                .shadow(color: .white, radius: 0, x: 4, y: 4)
                .id(n)
                .transition(.scale(scale: 1.6).combined(with: .opacity))
            Text(mode == .voice ? "Chuẩn bị nói đáp án…" : "Chuẩn bị…")
                .font(.kid(20, .heavy)).foregroundStyle(Theme.ink)
        }
    }

    private func startCountdown() {
        SoundFX.shared.play(.tap)
        outcome = nil
        run = nil
        lastAnswer = nil
        wrongAttempts = 0
        submit = .idle
        countdownTask?.cancel()
        voice.stop()
        let currentMode = mode
        countdownTask = Task {
            if currentMode == .voice {
                // Bật micro ngay lúc đếm ngược để câu đầu tiên nghe được liền.
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-demoVoice") {
                    voice.showDemo(heard: "năm mươi sáu")
                } else {
                    Task { await voice.start { answer($0) } }
                }
                #else
                Task { await voice.start { answer($0) } }
                #endif
            }
            for n in [3, 2, 1] {
                stage = .countdown(n)
                SoundFX.shared.play(.tap)
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            if currentMode == .voice && voice.isUnusable {
                stage = .ready
                return
            }
            let newSession = PracticeSession(settings: Self.settings(for: table, mode: currentMode),
                                             advanceDelay: ChallengeRules.correctPause)
            newSession.onAnswer = { [progress] fact, correct in progress.record(fact, correct: correct) }
            voice.nextAnswer(expecting: newSession.question?.answer)
            session = newSession
            stage = .playing
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoVoice") && !ProcessInfo.processInfo.arguments.contains("-autoplay") {
                voice.showDemo(heard: "hai mươi")
            }
            #endif
        }
    }

    // MARK: - Đang thi

    /// Nhận một đáp án (giọng nói hoặc bàn phím). Đúng: chuông rồi tự sang câu kế. Sai: báo sai, chờ trả lời lại.
    private func answer(_ value: Int) {
        guard stage == .playing, let session, session.phase == .asking, let q = session.question else { return }
        let correct = value == q.answer
        lastAnswer = LastAnswer(fact: q.fact, given: value, correct: correct)
        session.submit(value)
        if correct {
            SoundFX.shared.play(.correct)
        } else {
            wrongAttempts += 1
            SoundFX.shared.play(.wrong)
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        }
    }

    private func playing(_ session: PracticeSession) -> some View {
        GeometryReader { geo in
            let keyHeight = min(max(geo.size.height * 0.07, 56), 88)
            VStack(spacing: 14) {
                HStack {
                    Button {
                        SoundFX.shared.play(.tap)
                        countdownTask?.cancel()
                        voice.stop()
                        session.finish()
                        stage = .ready
                    } label: {
                        Text("Dừng").font(.kid(16, .black)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(Capsule().fill(Theme.cream))
                            .overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
                    }
                    Spacer()
                    Pill(text: "Câu \(min(session.answeredCount + 1, ChallengeRules.questions))/\(ChallengeRules.questions)")
                }
                TimelineView(.periodic(from: .now, by: 0.05)) { context in
                    let end = session.phase == .finished ? (session.lastCorrectAt ?? context.date) : context.date
                    Text(RaceTime.format(RaceTime.centiseconds(end.timeIntervalSince(session.startedAt))))
                        .font(.kid(40, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                }
                Panel(padding: 18) {
                    VStack(spacing: 14) {
                        Text("Bảng nhân \(table)").font(.kid(16, .heavy)).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 0)
                        if let q = session.question {
                            Equation(question: q, phase: session.phase == .correct ? .correct : .asking,
                                     typed: mode == .keypad ? session.typed : spokenNumber,
                                     fontSize: min(max((min(geo.size.width, 560) - 84) / 6, 34), 96), showSpeaker: false)
                                .modifier(Shake(animatableData: CGFloat(shakes)))
                        }
                        lastAnswerLine
                        Spacer(minLength: 0)
                        if mode == .voice {
                            voicePanel
                        } else {
                            NumberPad(canSubmit: !session.typed.isEmpty, keyHeight: keyHeight,
                                      onDigit: { session.typeDigit($0) },
                                      onBack: { session.backspace() },
                                      onOK: { if let v = Int(session.typed) { answer(v) } })
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(session.phase == .correct ? Theme.green : session.wrongTries > 0 ? Theme.coral : .clear, lineWidth: 5)
                )
                .animation(.easeOut(duration: 0.2), value: session.phase)
            }
            .padding(16)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: session.phase) { _, phase in
            if phase == .finished { complete(session) }
        }
        .onChange(of: session.question?.id) { _, _ in
            if mode == .voice, session.phase == .asking { voice.nextAnswer(expecting: session.question?.answer) }
        }
    }

    /// Số đang nghe được (hiện ngay vào ô đáp án khi người chơi nói).
    private var spokenNumber: String {
        VietnameseNumber.answers(in: voice.heard).last.map(String.init) ?? ""
    }

    @ViewBuilder
    private var lastAnswerLine: some View {
        if let session, session.phase == .correct {
            Text("Đúng rồi!").font(.kid(24, .black)).foregroundStyle(Theme.green)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
        } else if let session, session.wrongTries > 0, let a = lastAnswer, !a.correct {
            Text(mode == .voice ? "\(a.given) chưa đúng, nói lại nhé!" : "\(a.given) chưa đúng, bấm lại nhé!")
                .font(.kid(22, .black)).foregroundStyle(Theme.coral)
                .multilineTextAlignment(.center)
                .id("\(session.wrongTick)")
                .transition(.opacity)
        } else {
            Text(" ").font(.kid(24, .black))
        }
    }

    private var voicePanel: some View {
        let listening = voice.state == .listening
        return VStack(spacing: 6) {
            MicIndicator(listening: listening, size: 96, level: { voice.micLevel() })
            LevelBars(listening: listening, level: { voice.micLevel() })
            RecordingLabel(text: listening ? "Đang nghe, nói đáp án…" : voice.isUnusable ? "Không dùng được micro" : "Đang bật micro…",
                           listening: listening)
            Text(voice.heard.isEmpty ? " " : "Nghe được: “\(voice.heard)”")
                .font(.kid(15, .semibold)).foregroundStyle(Theme.inkSoft)
                .lineLimit(1).truncationMode(.head)
        }
        .padding(.bottom, 6)
    }

    // MARK: - Kết quả

    private func complete(_ session: PracticeSession) {
        guard stage == .playing, session.answeredCount >= ChallengeRules.questions, let end = session.lastCorrectAt else { return }
        voice.stop()
        AppAudio.useMicrophone(false)
        let time = RaceTime.centiseconds(end.timeIntervalSince(session.startedAt))
        let thisRun = Run(time: time, wrong: wrongAttempts)
        let result = records.record(table: table, time: time)
        run = thisRun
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

    private func done(_ o: ChallengeBook.Outcome, _ r: Run) -> some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            TitleText(text: o.isPersonalBest ? "Kỷ lục mới!" : o.isWeeklyBest ? "Kỷ lục tuần!" : "Hoàn thành!", size: 40)
            Panel(padding: 22) {
                VStack(spacing: 10) {
                    Text("Bảng \(table) · 10 câu")
                        .font(.kid(18, .heavy)).foregroundStyle(Theme.inkSoft)
                    Text(RaceTime.format(o.time)).font(.kid(54, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                    Text(r.wrong == 0 ? "Không sai câu nào!" : "Trả lời sai \(r.wrong) lần")
                        .font(.kid(16, .bold)).foregroundStyle(r.wrong == 0 ? Theme.green : Theme.coral)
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
    /// -autoplay "c,c,wc,c": mỗi nhóm là một câu; w = trả lời sai, c = đúng. -autoplayPace <ms>.
    /// Kiểu Nói: hiện dần từng chữ như đang nghe; kiểu Bấm số: hiện từng chữ số.
    private func startAutoplay() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-autoplay"), i + 1 < args.count else { return }
        let script = args[i + 1].split(separator: ",").map(String.init)
        let pace = args.firstIndex(of: "-autoplayPace").flatMap { Int(args[$0 + 1]) } ?? 350
        Task {
            for _ in 0..<200 where stage != .playing { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .milliseconds(300))
            for steps in script {
                for step in steps {
                    guard stage == .playing, let session, session.phase == .asking, let q = session.question else { return }
                    let value = step == "w" ? (q.answer >= 20 ? q.answer - 10 : q.answer + 1) : q.answer
                    try? await Task.sleep(for: .milliseconds(pace))
                    if mode == .voice {
                        let words = Self.words(value)
                        DemoLog.mark("kid:\(words.joined(separator: " "))")
                        for k in 1...words.count {
                            voice.showDemo(heard: words.prefix(k).joined(separator: " "))
                            try? await Task.sleep(for: .milliseconds(230))
                        }
                    } else {
                        for ch in String(value) {
                            session.typeDigit(Int(String(ch))!)
                            SoundFX.shared.play(.tap)
                            try? await Task.sleep(for: .milliseconds(170))
                        }
                    }
                    answer(value)
                    voice.showDemo(heard: "")
                    try? await Task.sleep(for: .milliseconds(step == "w" ? 650 : 50))
                }
                let id = session?.question?.id
                for _ in 0..<40 where session?.question?.id == id && stage == .playing {
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
        }
    }

    /// Cách đọc số tiếng Việt (để giả lập chữ nghe được khi quay demo).
    static func words(_ n: Int) -> [String] {
        let u = ["không", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín"]
        if n < 10 { return [u[n]] }
        if n == 10 { return ["mười"] }
        let t = n / 10, r = n % 10
        var w = t == 1 ? ["mười"] : [u[t], "mươi"]
        if r == 0 { return w }
        w.append(r == 5 ? "lăm" : (r == 1 && t >= 2) ? "mốt" : (r == 4 && t >= 2) ? "tư" : u[r])
        return w
    }

    private func showDemoDone() {
        run = Run(time: 1534, wrong: 1)
        outcome = ChallengeBook.Outcome(time: 1534, previousBest: 1971, isPersonalBest: true, isWeeklyBest: true, total: nil, weeklyTotal: nil)
        submit = .sent
        stage = .done
    }
    #endif
}
