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

/// Đọc tiếng Việt bằng giọng có sẵn của iOS (offline, miễn phí).
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speaker()

    private let synth = AVSpeechSynthesizer()
    private let voice = AVSpeechSynthesisVoice(language: "vi-VN")
    private var waiter: (id: ObjectIdentifier, continuation: CheckedContinuation<Void, Never>)?

    override private init() {
        super.init()
        synth.delegate = self
    }

    var hasVoice: Bool { voice != nil }
    var isSpeaking: Bool { synth.isSpeaking }
    var enabled: Bool { UserDefaults.standard.bool(forKey: Prefs.voiceOn) && hasVoice }

    func speak(_ text: String) {
        #if DEBUG
        DemoLog.mark("say:\(text)")
        #endif
        guard enabled else { return }
        stop()
        synth.speak(makeUtterance(text))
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
        let utterance = makeUtterance(text)
        await withCheckedContinuation { continuation in
            waiter = (ObjectIdentifier(utterance), continuation)
            synth.speak(utterance)
        }
    }

    func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        if let current = waiter {
            waiter = nil
            current.continuation.resume()
        }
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
}
