import SwiftUI

struct PracticeSetupView: View {
    let preset: Int?
    @Environment(SettingsStore.self) private var store
    @Environment(ProgressStore.self) private var progress
    @State private var s = PracticeSettings()
    @State private var loaded = false
    @State private var session: PracticeSession?

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    section("Chọn bảng nhân") { tablePicker }
                    section("Dạng câu hỏi") {
                        PillPicker(options: [(.product, "5 × 3 = ?"), (.missing, "5 × ? = 15"), (.mixed, "Trộn cả hai")],
                                   selection: $s.kind, columns: 3)
                    }
                    section("Thứ tự") {
                        PillPicker(options: [(.sequential, "Lần lượt 1 → 10"), (.random, "Xáo trộn")],
                                   selection: $s.order, columns: 2)
                    }
                    section("Số câu") {
                        VStack(spacing: 10) {
                            PillPicker(options: [(.ten, "10 câu"), (.twenty, "20 câu"), (.thirty, "30 câu")],
                                       selection: $s.length, columns: 3)
                            PillPicker(options: [(.allOnce, "Mỗi phép 1 lần"), (.endless, "Không giới hạn")],
                                       selection: $s.length, columns: 2)
                        }
                    }
                    section("Cách trả lời") {
                        PillPicker(options: answerOptions, selection: $s.answerMode, columns: answerOptions.count)
                        if s.answerMode == .voice {
                            Text("Nói đáp án, ví dụ \"chín\" hay \"hai mươi bốn\". Lần đầu máy sẽ hỏi quyền dùng micro. Nên luyện ở chỗ yên tĩnh.")
                                .font(.kid(14, .semibold))
                                .foregroundStyle(Theme.inkSoft)
                        }
                    }
                    section("Đồng hồ mỗi câu") {
                        PillPicker(options: PracticeSettings.timerOptions.map { ($0, $0 == 0 ? "Tắt" : "\($0) giây") },
                                   selection: $s.secondsPerQuestion, columns: 4)
                    }
                    section("Thêm") {
                        VStack(spacing: 14) {
                            Toggle(isOn: $s.tryUntilCorrect) {
                                toggleLabel("Sai thì thử lại đến khi đúng",
                                            s.tryUntilCorrect ? "Làm lại ngay câu đó" : "Hiện đáp án rồi qua câu")
                            }
                            Toggle(isOn: $s.retryWrong) {
                                toggleLabel("Hỏi lại câu sai sau vài câu", "Giúp nhớ lâu hơn")
                            }
                            if Speaker.shared.hasVoice {
                                Toggle(isOn: $s.readAloud) {
                                    toggleLabel("Đọc to câu hỏi", nil)
                                }
                            }
                        }
                        .tint(Theme.green)
                    }
                    .id("bottom")
                }
                .padding(20)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-scrollBottom") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
            #endif
            }
        }
        .safeAreaInset(edge: .bottom) { startBar }
        .kidNavTitle("Luyện tập")
        .onAppear(perform: load)
        .onChange(of: s) { _, new in
            if loaded { store.practice = new }
        }
        .onChange(of: s.answerMode) { _, mode in
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoVoice") { return }
            #endif
            if mode == .voice, loaded { Task { _ = await VoiceAnswer.requestPermissions() } }
        }
        .fullScreenCover(item: $session) { session in
            PracticeView(session: session)
        }
    }

    private var answerOptions: [(PracticeSettings.AnswerMode, String)] {
        var options: [(PracticeSettings.AnswerMode, String)] = [(.choices, "Chọn đáp án"), (.keypad, "Bấm số")]
        if VoiceAnswer.isSupported { options.append((.voice, "Nói")) }
        return options
    }

    private func load() {
        guard !loaded else { return }
        s = store.practice
        if let preset { s.tables = [preset] }
        if s.answerMode == .voice && !VoiceAnswer.isSupported { s.answerMode = .choices }
        loaded = true
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-keypad") { s.answerMode = .keypad }
        if args.contains("-choices") { s.answerMode = .choices }
        if args.contains("-voice") { s.answerMode = .voice }
        if let i = args.firstIndex(of: "-tables"), i + 1 < args.count {
            s.tables = Set(args[i + 1].split(separator: ",").compactMap { Int($0) })
        }
        if args.contains("-showAnswer") { s.tryUntilCorrect = false }
        if args.contains("-missing") { s.kind = .missing }
        if args.contains("-mixed") { s.kind = .mixed }
        if args.contains("-readAloud") { s.readAloud = true }
        if let i = args.firstIndex(of: "-timer"), i + 1 < args.count, let sec = Int(args[i + 1]) { s.secondsPerQuestion = sec }
        // Đợi màn cài đặt trượt vào xong rồi mới mở màn luyện tập (mở sớm quá iOS sẽ bỏ qua).
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            if let i = args.firstIndex(of: "-facts"), i + 1 < args.count {
                // Ví dụ: -facts 3x4,6x7 → luyện đúng các phép này theo thứ tự (để chụp ảnh).
                let facts = args[i + 1].split(separator: ",").compactMap { item -> Fact? in
                    let parts = item.split(separator: "x").compactMap { Int($0) }
                    return parts.count == 2 ? Fact(table: parts[0], multiplier: parts[1]) : nil
                }
                s.order = .sequential
                let demo = PracticeSession(settings: s, facts: facts)
                demo.onAnswer = { [progress] fact, correct in progress.record(fact, correct: correct) }
                session = demo
            }
            if args.contains("-autostart") { start() }
            if args.contains("-demoResult"), let demo = session {
                // Làm hết lượt: câu thứ 2 và thứ 5 trả lời sai một lần, rồi xem màn kết quả.
                var n = 0
                while demo.phase != .finished, let q = demo.question {
                    n += 1
                    if n == 2 || n == 5 { demo.submit(q.answer + 1) }
                    demo.submit(q.answer)
                    demo.advance()
                }
            }
            if args.contains("-demoWrong") {
                session?.submit(-1)
                if let wrong = session?.question?.choices.first(where: { $0 != session?.question?.answer }) { session?.submit(wrong) }
            }
        }
        #endif
    }

    private func start() {
        guard !s.tables.isEmpty else { return }
        SoundFX.shared.play(.tap)
        let newSession = PracticeSession(settings: s)
        newSession.onAnswer = { [progress] fact, correct in
            progress.record(fact, correct: correct)
        }
        session = newSession
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.kid(19, .black)).foregroundStyle(Theme.ink)
                content()
            }
        }
    }

    private func toggleLabel(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.kid(17, .bold)).foregroundStyle(Theme.ink)
            if let detail {
                Text(detail).font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private var tablePicker: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Fact.tables, id: \.self) { n in
                    let on = s.tables.contains(n)
                    Button {
                        SoundFX.shared.play(.tap)
                        if on { s.tables.remove(n) } else { s.tables.insert(n) }
                    } label: {
                        Text(on ? "\(n) ✓" : "\(n)")
                            .font(.kid(26, .black))
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .foregroundStyle(on ? .white : Theme.ink)
                            .background(Capsule().fill(on ? Theme.green : .white))
                            .overlay(Capsule().stroke(on ? Theme.greenDark : Theme.ink.opacity(0.25), lineWidth: 2))
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("Bảng \(n)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack(spacing: 10) {
                smallButton("Chọn hết") { s.tables = Set(Fact.tables) }
                smallButton("Bỏ chọn") { s.tables = [] }
                Spacer()
            }
        }
    }

    private func smallButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            SoundFX.shared.play(.tap)
            action()
        } label: {
            Text(title)
                .font(.kid(15, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .overlay(Capsule().stroke(Theme.ink.opacity(0.35), lineWidth: 2))
        }
        .buttonStyle(PressScaleStyle())
    }

    private var startBar: some View {
        VStack(spacing: 6) {
            Text(s.tables.isEmpty ? "Hãy chọn ít nhất 1 bảng nhé!" : s.summary)
                .font(.kid(14, .bold))
                .foregroundStyle(s.tables.isEmpty ? Theme.coral : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Button(action: start) {
                Text("Bắt đầu")
                    .font(.kid(26, .black))
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle.primary)
            .disabled(s.tables.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background(Theme.sun.opacity(0.95))
    }
}

/// Nhóm lựa chọn dạng viên: chọn thì nền xanh.
struct PillPicker<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var columns: Int = 2

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 10) {
            ForEach(options.indices, id: \.self) { i in
                let (value, title) = options[i]
                let on = value == selection
                Button {
                    SoundFX.shared.play(.tap)
                    selection = value
                } label: {
                    Text(title)
                        .font(.kid(16, .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(on ? .white : Theme.ink)
                        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(on ? Theme.green : .white))
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .stroke(on ? Theme.greenDark : Theme.ink.opacity(0.25), lineWidth: 2)
                        )
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
