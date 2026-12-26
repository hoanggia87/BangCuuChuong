import SwiftUI

struct PracticeView: View {
    let session: PracticeSession
    @Environment(\.dismiss) private var dismiss
    @State private var shakes = 0
    @State private var confetti = 0
    @State private var praise = Theme.praises[0]
    @State private var voice = VoiceAnswer()
    @State private var listenTask: Task<Void, Never>?
    @State private var demoPick: Int?

    private var usesVoice: Bool { session.settings.answerMode == .voice }

    var body: some View {
        ZStack {
            PlayfulBackground()
            if session.phase == .finished {
                ResultView(session: session) { dismiss() }
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else if let question = session.question {
                GeometryReader { geo in
                    content(question, size: geo.size)
                }
            }
            ConfettiView(trigger: confetti)
                .ignoresSafeArea()
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: session.phase)
        .onChange(of: session.phase) { _, phase in react(to: phase) }
        .onChange(of: session.question?.id) { _, _ in
            readQuestionIfNeeded()
            listenSoon(after: .milliseconds(400))
        }
        .onChange(of: session.wrongTick) { _, _ in
            reactToTryAgain()
            listenSoon(after: .milliseconds(600))
        }
        .onAppear {
            #if DEBUG
            startAutoplay()
            #endif
            readQuestionIfNeeded()
            #if DEBUG
            let demoVoice = ProcessInfo.processInfo.arguments.contains("-demoVoice")
            #else
            let demoVoice = false
            #endif
            if usesVoice && !demoVoice { AppAudio.useMicrophone(true) }
            listenSoon(after: .milliseconds(500))
        }
        .onDisappear {
            stopListening()
            Speaker.shared.stop()
            AppAudio.useMicrophone(false)
        }
    }

    /// Bố cục: thanh trên + một "máy tính bảng" màu kem chứa câu hỏi và chỗ trả lời.
    @ViewBuilder
    private func content(_ q: Question, size: CGSize) -> some View {
        let wide = size.width > size.height * 1.15
        let maxPanel: CGFloat = size.width > 900 ? 820 : 600
        let questionWidth = wide ? min(size.width * 0.48, 540) : min(size.width, maxPanel) - 64
        let fontSize = min(max((questionWidth - 20) / 6.0, 34), size.width > 900 ? 124 : 92)
        let keyHeight = min(max(size.height * 0.075, 58), 92)
        VStack(spacing: 12) {
            topBar
            Panel(padding: 18) {
                VStack(spacing: 14) {
                    cardHeader(q)
                    if wide {
                        HStack(spacing: 28) {
                            questionArea(q, fontSize: fontSize).frame(width: questionWidth)
                            answerArea(q, keyHeight: keyHeight).frame(maxWidth: 440)
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        Spacer(minLength: 0)
                        questionArea(q, fontSize: fontSize)
                        Spacer(minLength: 8)
                        answerArea(q, keyHeight: keyHeight)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(cardBorder, lineWidth: session.phase == .asking && session.wrongTries == 0 ? 0 : 4)
            )
        }
        .padding(16)
        .frame(maxWidth: wide ? 1100 : maxPanel)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cardBorder: Color {
        switch session.phase {
        case .correct: Theme.green
        case .wrong: Theme.coral
        default: session.wrongTries > 0 ? Theme.coral : .clear
        }
    }

    // MARK: - Thanh trên cùng

    private var topBar: some View {
        HStack(spacing: 10) {
            Button(action: stop) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Theme.cream))
                    .overlay(Circle().stroke(Theme.ink, lineWidth: 2))
            }
            .accessibilityLabel("Dừng luyện tập")
            Spacer(minLength: 4)
            Pill(text: "Đúng \(session.correctCount)")
            Pill(text: "Liên tiếp \(session.streak)")
        }
    }

    private func cardHeader(_ q: Question) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text(q.isRetry ? "Làm lại câu này" : "Bảng nhân \(q.fact.table)")
                    .font(.kid(16, .heavy))
                    .foregroundStyle(q.isRetry ? Theme.orangeDark : Theme.ink)
                Spacer(minLength: 8)
                if let total = session.total {
                    ProgressBar(value: Double(session.answeredCount) / Double(max(total, 1)))
                        .frame(maxWidth: 130)
                        .animation(.spring, value: session.answeredCount)
                    Text("\(min(session.questionNumber, total))/\(total)")
                        .font(.kid(15, .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.inkSoft)
                } else {
                    Text("Câu \(session.questionNumber)")
                        .font(.kid(15, .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            if session.settings.secondsPerQuestion > 0 {
                timerBar
            }
        }
    }

    private var timerBar: some View {
        let limit = Double(session.settings.secondsPerQuestion)
        let urgent = session.secondsLeft <= 3
        return HStack(spacing: 10) {
            Text("\(session.secondsLeft) giây")
                .font(.kid(14, .bold))
                .monospacedDigit()
                .foregroundStyle(urgent ? Theme.coral : Theme.inkSoft)
                .frame(width: 62, alignment: .leading)
            ProgressBar(value: session.phase == .asking ? Double(session.secondsLeft) / limit : 0,
                        color: urgent ? Theme.coral : Theme.orange, height: 8)
                .animation(.linear(duration: 1), value: session.secondsLeft)
        }
    }

    // MARK: - Câu hỏi

    private func questionArea(_ q: Question, fontSize: CGFloat) -> some View {
        VStack(spacing: 16) {
            Equation(question: q, phase: session.phase, typed: session.typed, fontSize: fontSize)
                .modifier(Shake(animatableData: CGFloat(shakes)))
            feedback(q)
                .frame(minHeight: 56)
        }
    }

    @ViewBuilder
    private func feedback(_ q: Question) -> some View {
        switch session.phase {
        case .asking where session.wrongTries > 0:
            VStack(spacing: 8) {
                Text("Chưa đúng, thử lại nhé!")
                    .font(.kid(22, .heavy))
                    .foregroundStyle(Theme.coral)
                if session.wrongTries >= 2 { hint(for: q) }
            }
            .transition(.opacity)
        case .asking:
            Text(session.settings.answerMode == .keypad ? "Bấm số rồi nhấn ✓"
                 : usesVoice ? "Nói đáp án thật rõ nhé!" : "Chọn đáp án đúng nhé!")
                .font(.kid(17, .bold))
                .foregroundStyle(Theme.inkSoft)
        case .correct:
            Text(session.streak >= 3 ? "\(praise) Đúng \(session.streak) câu liền!" : praise)
                .font(.kid(26, .black))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.green)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
        case .wrong(let picked):
            Text(picked == nil ? "Hết giờ mất rồi!" : "Chưa đúng rồi!")
                .font(.kid(24, .heavy))
                .foregroundStyle(Theme.coral)
                .transition(.opacity)
        case .finished:
            EmptyView()
        }
    }

    /// Sai từ lần 2: phép nhân nhỏ thì vẽ chấm tròn, lớn thì ghi phép cộng.
    @ViewBuilder
    private func hint(for q: Question) -> some View {
        let t = q.fact.table, m = q.fact.multiplier
        switch q.kind {
        case .product where m <= 5:
            DotGroups(table: t, times: m, dot: 13)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12).fill(.white))
        case .product:
            Text("Gợi ý: " + Array(repeating: "\(t)", count: m).joined(separator: " + "))
                .font(.kid(16, .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        case .missingMultiplier:
            Text("Gợi ý: đếm thêm \(t): " + (1...4).map { "\($0 * t)" }.joined(separator: ", ") + "…")
                .font(.kid(16, .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    // MARK: - Trả lời

    @ViewBuilder
    private func answerArea(_ q: Question, keyHeight: CGFloat) -> some View {
        if case .wrong = session.phase {
            WrongPanel(question: q) { session.advance() }
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if session.settings.answerMode == .choices {
            ChoiceGrid(question: q, phase: session.phase, eliminated: session.eliminated, height: keyHeight * 1.2,
                       touched: demoPick) { session.submit($0) }
        } else if usesVoice && !voice.isUnusable {
            VoicePad(voice: voice, size: keyHeight * 1.6, active: session.phase == .asking) {
                if voice.state == .listening {
                    stopListening()
                } else {
                    SoundFX.shared.play(.tap)
                    listenSoon(after: .zero)
                }
            }
        } else {
            if usesVoice {
                Text(voice.state == .denied
                     ? "Chưa được dùng micro (bật lại trong Cài đặt). Hãy bấm số nhé!"
                     : "Máy chưa nghe được tiếng Việt. Hãy bấm số nhé!")
                    .font(.kid(14, .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
            }
            NumberPad(canSubmit: !session.typed.isEmpty,
                      keyHeight: keyHeight,
                      onDigit: { session.typeDigit($0) },
                      onBack: { session.backspace() },
                      onOK: { session.submitTyped() })
                .allowsHitTesting(session.phase == .asking)
        }
    }

    // MARK: - Tự chơi (chỉ để quay video demo)

    #if DEBUG
    /// -autoplay "wwc,c,c": mỗi nhóm là một câu; w = chọn sai, c = chọn đúng. -autoplayPace <ms> = thời gian "nghĩ".
    private func startAutoplay() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-autoplay"), i + 1 < args.count else { return }
        let script = args[i + 1].split(separator: ",").map(String.init)
        let pace = args.firstIndex(of: "-autoplayPace").flatMap { Int(args[$0 + 1]) } ?? 900
        Task {
            try? await Task.sleep(for: .milliseconds(1400))
            for steps in script {
                for step in steps {
                    guard session.phase == .asking, let q = session.question else { return }
                    try? await Task.sleep(for: .milliseconds(pace))
                    let wrong = q.choices.first { $0 != q.answer && !session.eliminated.contains($0) } ?? q.answer + 1
                    if usesVoice {
                        // Kiểu Nói: hiện dần từng chữ như đang nghe
                        let value = step == "w" ? (q.answer >= 20 ? q.answer - 10 : q.answer + 1) : q.answer
                        let words = ChallengeView.words(value)
                        DemoLog.mark("kid:\(words.joined(separator: " "))")
                        for k in 1...words.count {
                            voice.showDemo(heard: words.prefix(k).joined(separator: " "))
                            try? await Task.sleep(for: .milliseconds(230))
                        }
                        session.submit(value)
                        voice.showDemo(heard: "")
                    } else {
                        let value = step == "w" ? wrong : q.answer
                        withAnimation(.easeOut(duration: 0.15)) { demoPick = value }
                        try? await Task.sleep(for: .milliseconds(220))
                        session.submit(value)
                        withAnimation(.easeOut(duration: 0.3)) { demoPick = nil }
                    }
                    try? await Task.sleep(for: .milliseconds(step == "w" ? 700 : 300))
                }
                // chờ sang câu kế
                let id = session.question?.id
                for _ in 0..<40 where session.question?.id == id && session.phase != .finished {
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
        }
    }
    #endif

    // MARK: - Hành vi

    private func stop() {
        SoundFX.shared.play(.tap)
        if session.answeredCount == 0 {
            dismiss()
        } else {
            session.finish()
        }
    }

    private func reactToTryAgain() {
        SoundFX.shared.play(.wrong)
        withAnimation(.linear(duration: 0.45)) { shakes += 1 }
        if session.wrongTries == 1 {
            Speaker.shared.speak(VoiceClips.wrongText)
        }
    }

    /// Tự bật micro cho câu hiện tại, sau khi giọng đọc của app nói xong (để micro không nghe nhầm).
    private func listenSoon(after delay: Duration) {
        guard usesVoice, session.phase == .asking, !voice.isUnusable else { return }
        #if DEBUG
        let demoArgs = ProcessInfo.processInfo.arguments
        if demoArgs.contains("-demoVoice") || demoArgs.contains("-autoplay") {
            voice.showDemo(heard: demoArgs.contains("-autoplay") ? "" : "hai mươi tư")
            return
        }
        #endif
        let questionID = session.question?.id
        let tick = session.wrongTick
        listenTask?.cancel()
        listenTask = Task {
            try? await Task.sleep(for: delay)
            var waited = 0
            while Speaker.shared.isSpeaking && waited < 80 {
                try? await Task.sleep(for: .milliseconds(100))
                waited += 1
            }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, session.phase == .asking,
                  session.question?.id == questionID, session.wrongTick == tick else { return }
            await voice.listen(expecting: session.question?.answer) { number in session.submit(number) }
        }
    }

    private func stopListening() {
        listenTask?.cancel()
        listenTask = nil
        voice.stop()
    }

    private func readQuestionIfNeeded() {
        guard session.settings.readAloud, session.phase == .asking, let q = session.question else { return }
        Speaker.shared.speak(q.spokenPrompt)
    }

    private func react(to phase: PracticeSession.Phase) {
        if phase != .asking { stopListening() }
        switch phase {
        case .correct:
            praise = Theme.praises.randomElement() ?? "Giỏi quá!"
            SoundFX.shared.play(.correct)
            if session.streak > 0, session.streak % 5 == 0 {
                confetti += 1
                if let line = Speaker.shared.cheer() { praise = line }
            }
        case .wrong:
            SoundFX.shared.play(.wrong)
            withAnimation(.linear(duration: 0.45)) { shakes += 1 }
            let questionID = session.question?.id
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                if case .wrong = session.phase, session.question?.id == questionID, let q = session.question {
                    Speaker.shared.speak(q.fact.spoken)
                }
            }
        case .finished:
            if !Speaker.shared.isCheering { Speaker.shared.stop() }
            SoundFX.shared.play(.fanfare)
            if session.stars >= 2 { confetti += 1 }
        case .asking:
            break
        }
    }
}

// MARK: - Phép tính

struct Equation: View {
    let question: Question
    let phase: PracticeSession.Phase
    let typed: String
    let fontSize: CGFloat
    var showSpeaker = true

    var body: some View {
        let f = question.fact
        HStack(spacing: fontSize * 0.16) {
            if question.kind == .product {
                Text("\(f.table)")
                op("×")
                Text("\(f.multiplier)")
                op("=")
                slot
            } else {
                Text("\(f.table)")
                op("×")
                slot
                op("=")
                Text("\(f.product)")
            }
        }
        .font(.kid(fontSize, .black))
        .monospacedDigit()
        .foregroundStyle(Theme.ink)
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            if showSpeaker && Speaker.shared.enabled {
                Button {
                    Speaker.shared.speak(question.spokenPrompt)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.inkSoft)
                        .padding(8)
                }
                .offset(x: 8, y: -fontSize * 0.45)
                .accessibilityLabel("Đọc câu hỏi")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(question.spokenPrompt)
    }

    private func op(_ symbol: String) -> some View {
        Text(symbol).foregroundStyle(Theme.green)
    }

    private var slot: some View {
        let done = phase != .asking
        return Text(done ? "\(question.answer)" : (typed.isEmpty ? "?" : typed))
            .foregroundStyle(done ? .white : (typed.isEmpty ? Theme.ochre : Theme.ink))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // Đủ rộng cho số 2 chữ số (tối đa 90); không cho hàng phép tính ép nhỏ lại.
            .frame(width: fontSize * 1.65)
            .fixedSize()
            .padding(.vertical, fontSize * 0.08)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(done ? Theme.green : Theme.orangeSoft.opacity(0.45)))
            .overlay {
                if !done {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Theme.ochre, style: StrokeStyle(lineWidth: 3, dash: [9, 7]))
                }
            }
            .contentTransition(.numericText())
    }
}

// MARK: - Chọn đáp án

private struct ChoiceGrid: View {
    let question: Question
    let phase: PracticeSession.Phase
    let eliminated: Set<Int>
    let height: CGFloat
    var touched: Int? = nil
    let onPick: (Int) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            ForEach(question.choices, id: \.self) { value in
                let isAnswer = value == question.answer
                let crossedOut = eliminated.contains(value)
                let won = phase == .correct && isAnswer
                Button {
                    onPick(value)
                } label: {
                    Text(won ? "\(value) ✓" : "\(value)")
                        .font(.kid(height * 0.45, .black))
                        .monospacedDigit()
                        .strikethrough(crossedOut, color: Theme.coral)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                }
                .buttonStyle(ChunkyButtonStyle(
                    color: won ? Theme.green : crossedOut ? Theme.coralSoft : .white,
                    textColor: won ? .white : crossedOut ? Theme.coral : Theme.ink,
                    edgeColor: won ? Theme.greenDark : crossedOut ? Theme.coral.opacity(0.35) : Theme.creamDark,
                    stroke: won ? nil : crossedOut ? Theme.coral.opacity(0.6) : Theme.ink.opacity(0.2),
                    capsule: true,
                    depth: 4))
                .allowsHitTesting(!crossedOut)
                .overlay {
                    if touched == value {
                        // Vòng tròn chỉ chỗ chạm (chỉ khi quay video demo)
                        Circle().fill(.white.opacity(0.55))
                            .overlay(Circle().stroke(Theme.ink.opacity(0.6), lineWidth: 3))
                            .frame(width: 64, height: 64)
                            .transition(.scale(scale: 1.6).combined(with: .opacity))
                    }
                }
                .opacity(phase == .correct && !isAnswer ? 0.4 : 1)
                .scaleEffect(won ? 1.05 : 1)
            }
        }
        .allowsHitTesting(phase == .asking)
        .id(question.id)
    }
}

// MARK: - Bàn phím số

struct NumberPad: View {
    let canSubmit: Bool
    let keyHeight: CGFloat
    let onDigit: (Int) -> Void
    let onBack: () -> Void
    let onOK: () -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 10) {
            ForEach(1...9, id: \.self) { digitKey($0) }
            Button {
                SoundFX.shared.play(.tap)
                onBack()
            } label: {
                Text("Xoá")
                    .font(.kid(keyHeight * 0.34, .heavy))
                    .frame(maxWidth: .infinity)
                    .frame(height: keyHeight)
            }
            .buttonStyle(ChunkyButtonStyle(color: Theme.cream, textColor: Theme.ink, edgeColor: Theme.creamDark,
                                           stroke: Theme.ink.opacity(0.2), cornerRadius: 18, depth: 4))
            digitKey(0)
            Button(action: onOK) {
                Text("✓")
                    .font(.kid(keyHeight * 0.5, .black))
                    .frame(maxWidth: .infinity)
                    .frame(height: keyHeight)
            }
            .buttonStyle(ChunkyButtonStyle(cornerRadius: 18, depth: 4))
            .opacity(canSubmit ? 1 : 0.5)
            .accessibilityLabel("Trả lời")
        }
    }

    private func digitKey(_ d: Int) -> some View {
        Button {
            SoundFX.shared.play(.tap)
            onDigit(d)
        } label: {
            Text("\(d)")
                .font(.kid(keyHeight * 0.5, .black))
                .frame(maxWidth: .infinity)
                .frame(height: keyHeight)
        }
        .buttonStyle(ChunkyButtonStyle(color: .white, textColor: Theme.ink, edgeColor: Theme.creamDark,
                                       stroke: Theme.ink.opacity(0.2), cornerRadius: 18, depth: 4))
    }
}

// MARK: - Nói đáp án

private struct VoicePad: View {
    let voice: VoiceAnswer
    let size: CGFloat
    let active: Bool
    let onTap: () -> Void

    var body: some View {
        let listening = voice.state == .listening
        VStack(spacing: 12) {
            Button(action: onTap) {
                MicIndicator(listening: listening, size: size, level: { voice.micLevel() })
            }
            .buttonStyle(PressScaleStyle())
            .disabled(!active)
            .accessibilityLabel(listening ? "Đang nghe, bấm để dừng" : "Bấm để nói đáp án")

            LevelBars(listening: listening, level: { voice.micLevel() })
            RecordingLabel(text: statusText, listening: listening)
            Text(voice.heard.isEmpty ? " " : "Nghe được: “\(voice.heard)”")
                .font(.kid(16, .semibold))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8)
    }

    private var statusText: String {
        switch voice.state {
        case .listening: "Đang nghe…"
        case .starting: "Chờ chút nhé…"
        default: "Bấm micro rồi nói đáp án"
        }
    }
}

// MARK: - Khi trả lời sai (chế độ hiện đáp án)

private struct WrongPanel: View {
    let question: Question
    let onNext: () -> Void
    @State private var ready = false

    var body: some View {
        let f = question.fact
        VStack(spacing: 10) {
            Text("Nhớ nhé:")
                .font(.kid(18, .bold))
                .foregroundStyle(Theme.inkSoft)
            Text("\(f.table) × \(f.multiplier) = \(f.product)")
                .font(.kid(42, .black))
                .monospacedDigit()
                .foregroundStyle(Theme.green)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text("\(f.table) được lấy \(f.multiplier) lần")
                .font(.kid(16, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Button {
                SoundFX.shared.play(.tap)
                onNext()
            } label: {
                Text("Tiếp tục")
                    .font(.kid(26, .black))
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle.primary)
            .disabled(!ready)
            .padding(.top, 6)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white))
        .task {
            // Chống người học bấm liên tục mà lướt qua đáp án đúng.
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation { ready = true }
        }
    }
}
