import AVFoundation
import Foundation
import Observation
import Speech

/// Nghe trong cả lượt thi. Micro bật một lần; mỗi câu trả lời dùng một lượt nhận dạng mới
/// (gọi `nextAnswer()`), nên chữ nghe được của câu trước không lẫn sang câu sau.
/// iOS tự tách đoạn khi người nói ngừng, nên không thể dựa vào chữ cộng dồn cả lượt.
@MainActor @Observable
final class VoiceStream {
    enum State: Equatable { case idle, starting, listening, denied, unavailable }

    private(set) var state: State = .idle
    /// Chữ nghe được cho câu hiện tại (hiển thị cho người chơi).
    private(set) var heard = ""

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private let box = RequestBox()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var token = 0
    @ObservationIgnored private var acceptTask: Task<Void, Never>?
    @ObservationIgnored private var onAnswer: ((Int) -> Void)?
    @ObservationIgnored private var active = false

    var isUnusable: Bool { state == .denied || state == .unavailable }

    /// Âm lượng micro hiện tại 0…1 (đọc mỗi khung hình để vẽ hiệu ứng ghi âm).
    func micLevel() -> Float {
        #if DEBUG
        if demoLevel { return Float(0.55 + 0.35 * sin(Date().timeIntervalSinceReferenceDate * 6)) }
        #endif
        return box.level
    }
    #if DEBUG
    @ObservationIgnored private var demoLevel = false
    #endif

    func start(onAnswer: @escaping (Int) -> Void) async {
        self.onAnswer = onAnswer
        active = true
        state = .starting
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable
            return
        }
        guard await VoiceAnswer.requestPermissions() else {
            state = .denied
            return
        }
        guard active else { return }

        AppAudio.useMicrophone(true)
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            state = .unavailable
            return
        }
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
        openRequest()
        state = .listening
    }

    func stop() {
        active = false
        onAnswer = nil
        endRequest()
        box.set(nil)
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        engine = nil
        if state == .listening || state == .starting { state = .idle }
    }

    /// Đáp án đúng của câu đang hỏi (để biết nên nhận ngay hay chờ thêm).
    @ObservationIgnored private var expected: Int?
    /// Chữ của đoạn trước khi iOS tự cắt đoạn giữa chừng, ví dụ "mười" | "tám".
    @ObservationIgnored private var carry = ""
    @ObservationIgnored private var carryTask: Task<Void, Never>?

    /// Bắt đầu nghe câu trả lời cho câu hỏi mới (có đáp án `expected`), bỏ mọi chữ đã nghe trước đó.
    func nextAnswer(expecting expected: Int?) {
        self.expected = expected
        carry = ""
        carryTask?.cancel()
        openRequest()
    }

    /// Mở lượt nhận dạng mới (giữ phần `carry` nếu đang chờ nối đoạn).
    private func openRequest() {
        guard active, engine != nil, let recognizer else { return }
        endRequest()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = (1...100).map(String.init) + (1...100).map(VietnameseNumber.words)
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request
        box.set(request)
        heard = carry
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(owner: self, token: token))
    }

    private func endRequest() {
        token += 1
        acceptTask?.cancel()
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
    }

    private func handle(text: String?, isFinal: Bool, failed: Bool, token t: Int) {
        guard t == token, active else { return }
        if let text, !text.isEmpty { consider(text, final: isFinal) }
        if (isFinal || failed) && t == token {
            // Lượt nhận dạng kết thúc (ngừng nói, hết giờ của Apple, lỗi): mở lượt mới để nghe tiếp.
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(failed ? 300 : 0))
                guard let self, self.token == t else { return }
                self.openRequest()
            }
        }
    }

    /// Lấy đáp án cuối cùng nghe được rồi quyết định nhận ngay hay chờ (xem AnswerJudge).
    private func consider(_ text: String, final: Bool) {
        acceptTask?.cancel()
        carryTask?.cancel()
        let full = carry.isEmpty ? text : carry + " " + text
        heard = String(full.suffix(40))
        guard let value = VietnameseNumber.answers(in: full).last else { return }

        if final, let expected, AnswerJudge.isSpokenPrefix(value, of: expected) {
            // iOS cắt đoạn ngay sau "mười": giữ lại để nối với đoạn sau ("tám" → 18).
            // Nếu một lúc không nói tiếp thì mới chấm.
            carry = full
            let snapshot = full
            carryTask = Task { [weak self] in
                try? await Task.sleep(for: AnswerJudge.prefixWait)
                guard !Task.isCancelled, let self, self.carry == snapshot else { return }
                self.accept(value)
            }
            return
        }
        switch AnswerJudge.decide(heard: value, expected: expected, settled: VietnameseNumber.lastIsSettled(in: full), final: final) {
        case .accept:
            accept(value)
        case .wait(let delay):
            let t = token
            acceptTask = Task { [weak self] in
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self, self.token == t else { return }
                self.accept(value)
            }
        }
    }

    private func accept(_ value: Int) {
        carry = ""
        carryTask?.cancel()
        openRequest()            // câu trả lời kế tiếp nghe trên lượt mới
        onAnswer?(value)
    }

    #if DEBUG
    /// Chỉ để chụp ảnh: trạng thái "đang nghe" mà không bật micro.
    func showDemo(heard text: String) {
        state = .listening
        heard = text
        demoLevel = true
    }
    #endif

    nonisolated private static func tapBlock(_ box: RequestBox) -> AVAudioNodeTapBlock {
        { buffer, _ in box.append(buffer) }
    }

    nonisolated private static func resultHandler(owner: VoiceStream, token: Int) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in owner.handle(text: text, isFinal: isFinal, failed: failed, token: token) }
        }
    }
}

/// Lượt nhận dạng hiện tại và âm lượng micro, dùng chung giữa luồng âm thanh và luồng giao diện.
final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var _level: Float = 0

    /// Âm lượng 0…1 (giữ đỉnh rồi giảm dần cho mượt).
    var level: Float { lock.withLock { _level } }

    func set(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock {
            self.request = request
            if request == nil { _level = 0 }
        }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        let measured = Self.level(of: buffer)
        lock.withLock {
            request?.append(buffer)
            _level = max(measured, _level * 0.82)
        }
    }

    /// Âm lượng của một đoạn âm thanh, quy về 0…1 (khoảng −50 dB đến −10 dB).
    static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<count { sum += samples[i] * samples[i] }
        let rms = (sum / Float(count)).squareRoot()
        let db = 20 * log10(max(rms, 0.000_01))
        return min(max((db + 50) / 40, 0), 1)
    }
}
