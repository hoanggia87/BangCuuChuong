import AVFoundation
import Foundation
import Observation
import Speech

/// Nghe liên tục trong cả lượt thi: mỗi đáp án mới nói ra được báo qua `onAnswer` ngay khi chắc chắn.
/// Khác `VoiceAnswer` (nghe từng câu), lớp này không phải bật lại micro ở mỗi câu nên nhanh hơn.
@MainActor @Observable
final class VoiceStream {
    enum State: Equatable { case idle, starting, listening, denied, unavailable }

    private(set) var state: State = .idle
    /// Phần chữ nghe được gần đây (hiển thị cho người chơi).
    private(set) var heard = ""

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var token = 0
    @ObservationIgnored private var consumed = 0
    @ObservationIgnored private var transcript = ""
    @ObservationIgnored private var acceptTask: Task<Void, Never>?
    @ObservationIgnored private var onAnswer: ((Int) -> Void)?
    @ObservationIgnored private var active = false

    /// Chờ thêm bao lâu với số có thể còn nói tiếp ("chín" → "chín mươi").
    static let settleDelay = Duration.milliseconds(500)

    var isUnusable: Bool { state == .denied || state == .unavailable }

    func start(onAnswer: @escaping (Int) -> Void) async {
        self.onAnswer = onAnswer
        active = true
        await begin()
    }

    func stop() {
        active = false
        onAnswer = nil
        teardown()
        if state == .listening || state == .starting { state = .idle }
    }

    /// Bỏ qua những gì đã nghe (gọi khi bắt đầu câu hỏi đầu tiên, để lời đếm ngược không bị tính).
    func discardHeard() {
        consumed = VietnameseNumber.answers(in: transcript).count
        heard = ""
    }

    private func begin() async {
        teardown()
        let myToken = token
        state = .starting
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable
            return
        }
        guard await VoiceAnswer.requestPermissions() else {
            state = .denied
            return
        }
        guard active, myToken == token else { return }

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
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(request))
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
        consumed = 0
        transcript = ""
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(owner: self, token: myToken))
        state = .listening
    }

    private func teardown() {
        token += 1
        acceptTask?.cancel()
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
    }

    private func handle(text: String?, isFinal: Bool, failed: Bool, token t: Int) {
        guard t == token else { return }
        if let text {
            transcript = text
            heard = String(text.suffix(40))
            deliver(settledOnly: !isFinal)
        }
        if isFinal || failed {
            // Apple ngắt nhận dạng sau một lúc: nhận nốt rồi bật lại nếu vẫn đang thi.
            deliver(settledOnly: false)
            if active { Task { await begin() } }
        }
    }

    /// Báo các đáp án mới. Số cuối nếu còn có thể nói tiếp thì chờ một chút rồi mới nhận.
    private func deliver(settledOnly: Bool) {
        acceptTask?.cancel()
        let answers = VietnameseNumber.answers(in: transcript)
        guard answers.count > consumed else { return }
        let lastReady = !settledOnly || VietnameseNumber.lastIsSettled(in: transcript)
        let readyCount = lastReady ? answers.count : answers.count - 1
        while consumed < readyCount {
            let value = answers[consumed]
            consumed += 1
            onAnswer?(value)
        }
        if consumed < answers.count {
            let t = token
            acceptTask = Task { [weak self] in
                try? await Task.sleep(for: Self.settleDelay)
                guard !Task.isCancelled, let self, self.token == t else { return }
                self.deliver(settledOnly: false)
            }
        }
    }

    #if DEBUG
    /// Chỉ để chụp ảnh: trạng thái "đang nghe" mà không bật micro.
    func showDemo(heard text: String) {
        state = .listening
        heard = text
    }
    #endif

    nonisolated private static func tapBlock(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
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
