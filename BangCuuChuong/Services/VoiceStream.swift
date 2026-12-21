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

    /// Chờ thêm bao lâu với số có thể còn nói tiếp ("chín" → "chín mươi").
    static let settleDelay = Duration.milliseconds(500)

    var isUnusable: Bool { state == .denied || state == .unavailable }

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
        nextAnswer()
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

    /// Bắt đầu nghe câu trả lời mới, bỏ mọi chữ đã nghe trước đó.
    func nextAnswer() {
        guard active, engine != nil, let recognizer else { return }
        endRequest()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = (1...100).map(String.init)
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request
        box.set(request)
        heard = ""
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
        if let text {
            heard = String(text.suffix(40))
            consider(text, final: isFinal)
        }
        if (isFinal || failed) && t == token {
            // Lượt nhận dạng kết thúc (im lặng lâu, hết giờ của Apple, lỗi): mở lượt mới để nghe tiếp.
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(failed ? 300 : 0))
                guard let self, self.token == t else { return }
                self.nextAnswer()
            }
        }
    }

    /// Lấy đáp án cuối cùng nghe được. Số còn có thể nói tiếp thì chờ một chút rồi mới nhận.
    private func consider(_ text: String, final: Bool) {
        acceptTask?.cancel()
        guard let value = VietnameseNumber.answers(in: text).last else { return }
        if final || VietnameseNumber.lastIsSettled(in: text) {
            accept(value)
        } else {
            let t = token
            acceptTask = Task { [weak self] in
                try? await Task.sleep(for: Self.settleDelay)
                guard !Task.isCancelled, let self, self.token == t else { return }
                self.accept(value)
            }
        }
    }

    private func accept(_ value: Int) {
        nextAnswer()            // câu trả lời kế tiếp nghe trên lượt mới
        onAnswer?(value)
    }

    #if DEBUG
    /// Chỉ để chụp ảnh: trạng thái "đang nghe" mà không bật micro.
    func showDemo(heard text: String) {
        state = .listening
        heard = text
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

/// Lượt nhận dạng hiện tại, dùng chung giữa luồng âm thanh (micro) và luồng giao diện.
private final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func set(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock { self.request = request }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock { request?.append(buffer) }
    }
}
