import AVFoundation
import Foundation
import Observation
import Speech

/// Đọc số từ câu nói tiếng Việt: "chín" → 9, "hai mươi bốn" → 24, "mười lăm" → 15,
/// "bốn lăm" → 45, "một trăm" → 100, hoặc chữ số "24". Lấy số cuối cùng người học nói,
/// nên "ba nhân ba bằng chín" → 9.
enum VietnameseNumber {
    private static let units: [String: Int] = [
        "một": 1, "mốt": 1, "hai": 2, "ba": 3, "bốn": 4, "tư": 4,
        "năm": 5, "lăm": 5, "nhăm": 5, "sáu": 6, "bảy": 7, "bẩy": 7, "tám": 8, "chín": 9,
    ]

    private enum Last { case none, unit, ten, tens, hundred, linh, done }

    /// Một số đọc được: giá trị và vị trí (chỉ số từ đầu, từ cuối) trong câu.
    struct Span: Equatable { let value: Int; let start: Int; let end: Int }

    static func lastNumber(in text: String) -> Int? { numbers(in: text).last }

    static func numbers(in text: String) -> [Int] { spans(in: text).spans.map(\.value) }

    /// Chỉ lấy đáp án: bỏ các số đứng cạnh chữ "nhân" (số trong đề), nên
    /// "bảy nhân tám bằng năm mươi sáu" → [56].
    static func answers(in text: String) -> [Int] {
        let (tokens, spans) = spans(in: text)
        let multiply: Set<String> = ["nhân", "x", "lần"]
        return spans.filter { span in
            let before = span.start > 0 ? tokens[span.start - 1] : ""
            let after = span.end + 1 < tokens.count ? tokens[span.end + 1] : ""
            return !multiply.contains(before) && !multiply.contains(after)
        }.map(\.value)
    }

    /// Số cuối câu đã chắc chắn chưa (để nhận ngay, không phải chờ):
    /// "năm mươi sáu", "mười lăm", "56" thì chắc; "chín" (có thể thành "chín mươi"), "hai mươi", "mười" thì chờ thêm.
    static func lastIsSettled(in text: String) -> Bool {
        let (tokens, spans) = spans(in: text)
        guard let last = spans.last, last.end == tokens.count - 1 else { return true }
        if Int(tokens[last.end]) != nil { return last.value >= 10 && (last.value % 10 != 0 || last.value >= 100) }
        return last.value >= 11 && last.value % 10 != 0
    }

    static func spans(in text: String) -> (tokens: [String], spans: [Span]) {
        let tokens = text.precomposedStringWithCanonicalMapping.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        var out: [Span] = []
        var current: Int?
        var start = 0
        var end = 0
        var last = Last.none

        func flush() {
            if let current { out.append(Span(value: current, start: start, end: end)) }
            current = nil
            last = .none
        }
        func begin(_ value: Int, at i: Int) {
            flush()
            current = value
            start = i
            end = i
        }

        for (i, token) in tokens.enumerated() {
            if let digits = Int(token) {
                if (1...9).contains(digits), let c = current, last == .ten || last == .tens {
                    current = c + digits          // "mười 8" = 18, "20 4" = 24
                    end = i
                    last = .done
                } else {
                    begin(digits, at: i)
                    if digits == 10 {
                        last = .ten
                    } else if digits % 10 == 0, (20...90).contains(digits) {
                        last = .tens
                    } else {
                        flush()
                    }
                }
            } else if let unit = units[token] {
                if let c = current, [.ten, .tens, .hundred, .linh].contains(last) {
                    current = c + unit
                    end = i
                    last = .done
                } else if let c = current, last == .unit, (2...9).contains(c) {
                    current = c * 10 + unit          // nói tắt: "hai tư" = 24
                    end = i
                    last = .done
                } else {
                    begin(unit, at: i)
                    last = .unit
                }
            } else if token == "mười" {
                if let c = current, last == .hundred || last == .linh {
                    current = c + 10
                    end = i
                } else {
                    begin(10, at: i)
                }
                last = .ten
            } else if token == "mươi" {
                if let c = current, last == .unit {
                    current = c * 10
                    end = i
                    last = .tens
                }
            } else if token == "trăm" {
                if let c = current, last == .unit {
                    current = c * 100
                    end = i
                    last = .hundred
                }
            } else if token == "linh" || token == "lẻ" {
                if last == .hundred { last = .linh }
            } else {
                flush()
            }
        }
        flush()
        return (tokens, out)
    }
}

/// Quyết định nhận ngay hay chờ thêm một số vừa nghe được, dựa vào đáp án đúng của câu đang hỏi.
/// Trình nhận dạng tiếng Việt thường trả "mười" trước rồi mới thành "mười tám", nên không được chấm sai vội.
enum AnswerJudge {
    enum Decision: Equatable { case accept, wait(Duration) }

    /// Chờ tối đa bao lâu khi số nghe được có thể là phần đầu của đáp án đúng.
    static let prefixWait = Duration.milliseconds(1300)
    /// Chờ bao lâu với số còn có thể nói tiếp ("chín" → "chín mươi").
    static let settleWait = Duration.milliseconds(500)

    /// `heard` có thể là phần đầu khi đọc `expected` không: 18 "mười tám" → 10; 24 "hai mươi tư" → 2, 20; 90 "chín mươi" → 9.
    static func isSpokenPrefix(_ heard: Int, of expected: Int) -> Bool {
        guard heard != expected else { return false }
        switch expected {
        case 11...19: return heard == 10 || heard == 1
        case 20...99: return heard == expected / 10 || (expected % 10 != 0 && heard == expected / 10 * 10)
        default: return false
        }
    }

    static func decide(heard: Int, expected: Int?, settled: Bool, final: Bool) -> Decision {
        if final || heard == expected { return .accept }
        if let expected, isSpokenPrefix(heard, of: expected) { return .wait(prefixWait) }
        return settled ? .accept : .wait(settleWait)
    }
}

/// Nghe người học nói đáp án bằng nhận dạng giọng nói tiếng Việt của iOS.
/// Dùng trên máy nếu máy hỗ trợ; nếu không, iOS gửi âm thanh lên máy chủ Apple để nhận dạng.
/// App không lưu âm thanh hay chữ nhận được.
@MainActor @Observable
final class VoiceAnswer {
    enum State: Equatable { case idle, starting, listening, denied, unavailable }

    private(set) var state: State = .idle
    /// Chữ nhận được trong lần nghe hiện tại.
    private(set) var heard = ""

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    @ObservationIgnored private let box = RequestBox()
    /// Đáp án đúng của câu đang hỏi (để không chấm sai vội khi mới nghe được "mười" của "mười tám").
    @ObservationIgnored private var expected: Int?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var token = 0
    @ObservationIgnored private var acceptTask: Task<Void, Never>?
    @ObservationIgnored private var timeoutTask: Task<Void, Never>?
    @ObservationIgnored private var onNumber: ((Int) -> Void)?

    /// Người học ngừng nói bao lâu thì chốt số (tránh "mười" bị chốt trước khi nói "lăm").
    static let settleDelay = Duration.milliseconds(700)
    /// Nghe tối đa bao lâu mỗi lần.
    static let listenLimit = Duration.seconds(10)

    static var isSupported: Bool { SFSpeechRecognizer(locale: Locale(identifier: "vi-VN")) != nil }

    var isUnusable: Bool { state == .denied || state == .unavailable }

    /// Âm lượng micro hiện tại 0…1 (để vẽ hiệu ứng ghi âm).
    func micLevel() -> Float { box.level }

    func listen(expecting expected: Int? = nil, onNumber: @escaping (Int) -> Void) async {
        stop()
        self.expected = expected
        let myToken = token
        state = .starting
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable
            return
        }
        guard await Self.requestPermissions() else {
            state = .denied
            return
        }
        guard myToken == token else { return }

        AppAudio.useMicrophone(true)
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            state = .unavailable
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = (1...100).map(String.init)
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }

        box.set(request)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(box))
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            state = .unavailable
            return
        }
        self.engine = engine
        self.request = request
        self.onNumber = onNumber
        heard = ""
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(owner: self, token: myToken))
        state = .listening
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: Self.listenLimit)
            guard !Task.isCancelled, let self, self.token == myToken else { return }
            self.stop()
        }
    }

    #if DEBUG
    /// Chỉ để chụp ảnh giới thiệu: hiện trạng thái "đang nghe" mà không bật micro.
    func showDemo(heard text: String) {
        state = .listening
        heard = text
    }
    #endif

    func stop() {
        token += 1
        acceptTask?.cancel()
        timeoutTask?.cancel()
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        box.set(nil)
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
        onNumber = nil
        if state == .listening || state == .starting { state = .idle }
    }

    /// Gọi khi phụ huynh chọn chế độ "Nói" để hộp xin quyền hiện ra ngay ở màn cài đặt.
    nonisolated static func requestPermissions() async -> Bool {
        #if DEBUG
        // Quay video demo (tự chơi): không hiện hộp xin quyền của iOS.
        let demoArgs = ProcessInfo.processInfo.arguments
        if demoArgs.contains("-autoplay") || demoArgs.contains("-demoVoice") { return true }
        #endif
        let speechOK: Bool
        if SFSpeechRecognizer.authorizationStatus() == .authorized {
            speechOK = true
        } else {
            speechOK = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
        }
        guard speechOK else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    private func handle(text: String?, isFinal: Bool, failed: Bool, token t: Int) {
        guard t == token else { return }
        if let text {
            heard = text
            acceptTask?.cancel()
            if let number = VietnameseNumber.lastNumber(in: text) {
                switch AnswerJudge.decide(heard: number, expected: expected,
                                          settled: VietnameseNumber.lastIsSettled(in: text), final: isFinal) {
                case .accept:
                    accept(number)
                case .wait(let delay):
                    acceptTask = Task { [weak self] in
                        try? await Task.sleep(for: max(delay, Self.settleDelay))
                        guard !Task.isCancelled, let self, self.token == t else { return }
                        self.accept(number)
                    }
                }
                return
            }
        }
        if isFinal || failed { stop() }
    }

    private func accept(_ number: Int) {
        let callback = onNumber
        stop()
        callback?(number)
    }

    nonisolated private static func tapBlock(_ box: RequestBox) -> AVAudioNodeTapBlock {
        { buffer, _ in box.append(buffer) }
    }

    nonisolated private static func resultHandler(owner: VoiceAnswer, token: Int) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in owner.handle(text: text, isFinal: isFinal, failed: failed, token: token) }
        }
    }
}
