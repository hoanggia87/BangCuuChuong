import Foundation
import Observation

enum Prefs {
    static let soundOn = "soundOn"
    static let voiceOn = "voiceOn"
}

/// Mức thuộc của từng phép tính (0–3), lưu trên máy.
/// Trả lời đúng +1, sai −1. Một bảng được 1 sao khi tổng mức ≥ 10, 3 sao khi cả 10 phép đều mức 3.
@MainActor @Observable
final class ProgressStore {
    private(set) var levels: [String: Int]
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "factLevels.v1"
    static let maxLevel = 3

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        levels = (defaults.dictionary(forKey: Self.key) as? [String: Int]) ?? [:]
    }

    func level(_ fact: Fact) -> Int { levels[fact.id] ?? 0 }

    func record(_ fact: Fact, correct: Bool) {
        let old = level(fact)
        levels[fact.id] = correct ? min(Self.maxLevel, old + 1) : max(0, old - 1)
        defaults.set(levels, forKey: Self.key)
    }

    func stars(for table: Int) -> Int {
        Fact.facts(of: table).map { level($0) }.reduce(0, +) / Fact.multipliers.count
    }

    var totalStars: Int { Fact.tables.map { stars(for: $0) }.reduce(0, +) }

    var masteredCount: Int { levels.values.filter { $0 >= Self.maxLevel }.count }

    func reset() {
        levels = [:]
        defaults.removeObject(forKey: Self.key)
    }

    #if DEBUG
    /// Dữ liệu mẫu để chụp màn hình.
    func seedDemo() {
        for t in Fact.tables {
            for m in Fact.multipliers {
                levels["\(t)x\(m)"] = t <= 3 ? 3 : t <= 5 ? (m <= 7 ? 3 : 2) : t == 6 ? (m <= 4 ? 2 : 1) : (m <= 2 ? 1 : 0)
            }
        }
    }
    #endif
}

@MainActor @Observable
final class SettingsStore {
    var practice: PracticeSettings {
        didSet { save() }
    }
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "practiceSettings.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(PracticeSettings.self, from: data) {
            practice = saved
        } else {
            practice = PracticeSettings()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(practice) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
