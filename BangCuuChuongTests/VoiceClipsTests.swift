import Foundation
import Testing
@testable import BangCuuChuong

/// Giọng đọc thu sẵn: mọi câu app đọc đều phải có tệp âm thanh đi kèm.
struct VoiceClipsTests {
    @Test func mapsEverySpokenLine() {
        let f = Fact(table: 7, multiplier: 6)
        #expect(VoiceClips.names[f.spoken] == "f_7_6")
        #expect(VoiceClips.names[Question(id: 1, fact: f, kind: .product, isRetry: false, choices: [42]).spokenPrompt] == "p_7_6")
        #expect(VoiceClips.names[Question(id: 1, fact: f, kind: .missingMultiplier, isRetry: false, choices: [6]).spokenPrompt] == "m_7_6")
        #expect(VoiceClips.names[VoiceClips.wrongText] == "wrong")
        #expect(VoiceClips.names.count == 9 * 10 * 3 + 1)
    }

    @Test func everyClipIsBundled() {
        let missing = VoiceClips.names.values.filter { VoiceClips.url($0) == nil }.sorted()
        #expect(missing.isEmpty, "Thiếu tệp: \(missing.prefix(10))")
    }

    @Test func twentyCheersWithClips() {
        let cheers = VoiceClips.cheers()
        #expect(cheers.count == 20)
        for i in cheers.indices {
            #expect(VoiceClips.url(String(format: "cheer_%02d", i + 1)) != nil)
        }
    }
}
