import AVFoundation
import UIKit

@MainActor
enum AppAudio {
    private static var wantsMic = false
    private static var configuredMic: Bool?

    /// Phát cả khi gạt im lặng (giọng đọc là nội dung học); trộn với nhạc app khác.
    static func activate() { configure() }

    /// Bật/tắt chế độ thu âm (chỉ khi người học trả lời bằng giọng nói).
    static func useMicrophone(_ on: Bool) {
        wantsMic = on
        configure()
    }

    private static func configure() {
        guard configuredMic != wantsMic else { return }
        let session = AVAudioSession.sharedInstance()
        if wantsMic {
            try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
        } else {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        }
        try? session.setActive(true)
        configuredMic = wantsMic
    }
}

/// Hiệu ứng âm thanh tự tổng hợp (không cần file âm thanh) + rung nhẹ.
@MainActor
final class SoundFX {
    static let shared = SoundFX()

    enum Effect { case tap, correct, wrong, fanfare }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var cache: [Effect: AVAudioPCMBuffer] = [:]
    private var wired = false
    private let impact = UIImpactFeedbackGenerator(style: .light)
    private let notify = UINotificationFeedbackGenerator()

    private init() {}

    var enabled: Bool { UserDefaults.standard.bool(forKey: Prefs.soundOn) }

    func play(_ effect: Effect) {
        #if DEBUG
        DemoLog.mark("sfx:\(effect)")
        #endif
        haptic(effect)
        guard enabled, prepareEngine(), let buffer = buffer(for: effect) else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    private func haptic(_ effect: Effect) {
        switch effect {
        case .tap: impact.impactOccurred()
        case .correct, .fanfare: notify.notificationOccurred(.success)
        case .wrong: notify.notificationOccurred(.error)
        }
    }

    private func prepareEngine() -> Bool {
        AppAudio.activate()
        if !wired {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            wired = true
        }
        if !engine.isRunning {
            do { try engine.start() } catch { return false }
        }
        return true
    }

    private func buffer(for effect: Effect) -> AVAudioPCMBuffer? {
        if let cached = cache[effect] { return cached }
        let notes: [(freq: Double, dur: Double)]
        var volume = 0.28
        switch effect {
        case .tap:
            notes = [(880, 0.05)]
            volume = 0.12
        case .correct:
            notes = [(1046.5, 0.09), (1318.5, 0.09), (1568.0, 0.2)]
        case .wrong:
            notes = [(392.0, 0.14), (311.1, 0.28)]
            volume = 0.24
        case .fanfare:
            notes = [(523.25, 0.12), (659.25, 0.12), (783.99, 0.12), (1046.5, 0.4)]
        }
        let rate = format.sampleRate
        let total = notes.reduce(0) { $0 + Int($1.dur * rate) }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        var index = 0
        for note in notes {
            let frames = Int(note.dur * rate)
            for k in 0..<frames {
                let t = Double(k) / rate
                let attack = min(1, t / 0.006)
                let release = min(1, Double(frames - k) / (0.01 * rate))
                let decay = exp(-t * 6)
                let wave = sin(2 * .pi * note.freq * t) + 0.3 * sin(4 * .pi * note.freq * t)
                channel[index] = Float(wave * attack * release * decay * volume)
                index += 1
            }
        }
        buffer.frameLength = AVAudioFrameCount(total)
        cache[effect] = buffer
        return buffer
    }
}

/// Giọng đọc thu sẵn (ElevenLabs, xem tools/voice/elevenlabs.py), đóng trong app dưới dạng tệp .m4a.
/// Tên tệp: f_<bảng>_<thừa số> (đọc bảng), p_… (câu hỏi), m_… (câu hỏi ngược), wrong, cheer_01…
enum VoiceClips {
    static let wrongText = "Chưa đúng rồi, thử lại nhé!"

    /// Câu đọc → tên tệp. Câu nào không có trong bảng thì đọc bằng giọng iOS.
    static let names: [String: String] = {
        var map = [wrongText: "wrong"]
        for t in Fact.tables {
            for f in Fact.facts(of: t) {
                let m = f.multiplier
                map[f.spoken] = "f_\(t)_\(m)"
                map[Question(id: 0, fact: f, kind: .product, isRetry: false, choices: []).spokenPrompt] = "p_\(t)_\(m)"
                map[Question(id: 0, fact: f, kind: .missingMultiplier, isRetry: false, choices: []).spokenPrompt] = "m_\(t)_\(m)"
            }
        }
        return map
    }()

    static func url(_ name: String, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: name, withExtension: "m4a")
    }

    static func url(for text: String, in bundle: Bundle = .main) -> URL? {
        names[text].flatMap { url($0, in: bundle) }
    }

    /// Câu chúc mừng (chữ hiện trên màn hình) theo thứ tự tệp cheer_01, cheer_02…
    static func cheers(in bundle: Bundle = .main) -> [String] {
        guard let url = bundle.url(forResource: "cheers", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return list
    }
}

/// Đọc tiếng Việt: ưu tiên giọng thu sẵn; câu không có tệp thì dùng giọng có sẵn của iOS (offline, miễn phí).
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    static let shared = Speaker()

    private let synth = AVSpeechSynthesizer()
    private let voice = AVSpeechSynthesisVoice(language: "vi-VN")
    private let hasClips = VoiceClips.url("wrong") != nil
    private let cheerLines = VoiceClips.cheers()
    private var cheerBag: [Int] = []
    private var player: AVAudioPlayer?
    /// Đang phát câu chúc mừng: câu đọc kế tiếp chờ phát xong rồi mới đọc.
    private var cheering = false
    private var pending: String?
    private var waiter: (id: ObjectIdentifier, continuation: CheckedContinuation<Void, Never>)?

    override private init() {
        super.init()
        synth.delegate = self
    }

    var hasVoice: Bool { hasClips || voice != nil }
    var isSpeaking: Bool { synth.isSpeaking || player?.isPlaying == true || pending != nil }
    var enabled: Bool { UserDefaults.standard.bool(forKey: Prefs.voiceOn) && hasVoice }
    var isCheering: Bool { cheering }

    func speak(_ text: String) {
        #if DEBUG
        DemoLog.mark("say:\(text)")
        #endif
        guard enabled else { return }
        if cheering {
            pending = text
            return
        }
        stop()
        if let url = VoiceClips.url(for: text) {
            play(url)
        } else if voice != nil {
            synth.speak(makeUtterance(text))
        }
    }

    /// Đọc và chờ đọc xong (dùng cho "Đọc cả bảng").
    func speakAndWait(_ text: String) async {
        #if DEBUG
        DemoLog.mark("say:\(text)")
        #endif
        guard enabled else {
            try? await Task.sleep(for: .milliseconds(900))
            return
        }
        stop()
        if let url = VoiceClips.url(for: text), let p = play(url) {
            await withCheckedContinuation { continuation in
                waiter = (ObjectIdentifier(p), continuation)
            }
        } else if voice != nil {
            let utterance = makeUtterance(text)
            await withCheckedContinuation { continuation in
                waiter = (ObjectIdentifier(utterance), continuation)
                synth.speak(utterance)
            }
        }
    }

    /// Phát một câu chúc mừng ngẫu nhiên (không lặp lại cho tới khi hết lượt). Trả về chữ để hiện lên màn hình.
    @discardableResult
    func cheer() -> String? {
        guard enabled, !cheerLines.isEmpty else { return nil }
        if cheerBag.isEmpty { cheerBag = Array(cheerLines.indices).shuffled() }
        let i = cheerBag.removeLast()
        let text = cheerLines[i]
        #if DEBUG
        DemoLog.mark("cheer:\(text)")
        #endif
        guard let url = VoiceClips.url(String(format: "cheer_%02d", i + 1)) else { return text }
        stop()
        if play(url) != nil { cheering = true }
        return text
    }

    func stop() {
        cheering = false
        pending = nil
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        player?.stop()
        player = nil
        if let current = waiter {
            waiter = nil
            current.continuation.resume()
        }
    }

    @discardableResult
    private func play(_ url: URL) -> AVAudioPlayer? {
        AppAudio.activate()
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.delegate = self
        player = p
        p.play()
        return p
    }

    private func makeUtterance(_ text: String) -> AVSpeechUtterance {
        AppAudio.activate()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        utterance.pitchMultiplier = 1.1
        return utterance
    }

    private func didEnd(_ id: ObjectIdentifier) {
        if let p = player, ObjectIdentifier(p) == id {
            player = nil
            if cheering {
                cheering = false
                if let next = pending {
                    pending = nil
                    speak(next)
                }
            }
        }
        guard let current = waiter, current.id == id else { return }
        waiter = nil
        current.continuation.resume()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.didEnd(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.didEnd(id) }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.didEnd(id) }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.didEnd(id) }
    }
}
