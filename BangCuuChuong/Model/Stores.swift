import Foundation
import Observation

enum Prefs {
    static let soundOn = "soundOn"
    static let voiceOn = "voiceOn"
}

/// Mức thuộc của từng phép tính (0–3), lưu trên máy và đồng bộ iCloud (Apple ID đang đăng nhập).
/// Trả lời đúng +1, sai −1. Một bảng được 1 sao khi tổng mức ≥ 10, 3 sao khi cả 10 phép đều mức 3.
/// Không đăng nhập iCloud thì vẫn lưu trên máy như bình thường.
@MainActor @Observable
final class ProgressStore {
    private(set) var levels: [String: Int] = [:]
    @ObservationIgnored private var snapshot = ProgressSnapshot()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud: CloudKeyValueStore?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var observer: (any NSObjectProtocol)?
    private static let localKey = "factProgress.v2"
    /// Bản 1.0.0 lưu [String: Int] không có mốc thời gian.
    private static let legacyKey = "factLevels.v1"
    static let cloudKey = "progress.v1"
    static let maxLevel = 3

    init(defaults: UserDefaults = .standard,
         cloud: CloudKeyValueStore? = NSUbiquitousKeyValueStore.default,
         now: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.cloud = cloud
        self.now = now
        if let data = defaults.data(forKey: Self.localKey),
           let saved = try? JSONDecoder().decode(ProgressSnapshot.self, from: data) {
            snapshot = saved
        } else if let legacy = defaults.dictionary(forKey: Self.legacyKey) as? [String: Int] {
            // Chưa có mốc thời gian: coi như rất cũ để dữ liệu mới hơn từ máy khác được ưu tiên.
            snapshot.facts = legacy.mapValues { .init(level: $0, updatedAt: 1) }
            saveLocal()
            defaults.removeObject(forKey: Self.legacyKey)
        }
        levels = snapshot.levels

        if let cloud {
            observer = NotificationCenter.default.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                object: cloud, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.pullFromCloud() }
            }
            cloud.synchronize()
            pullFromCloud()
        }
    }

    func level(_ fact: Fact) -> Int { levels[fact.id] ?? 0 }

    func record(_ fact: Fact, correct: Bool) {
        let old = level(fact)
        let new = correct ? min(Self.maxLevel, old + 1) : max(0, old - 1)
        let previous = snapshot.facts[fact.id]?.updatedAt ?? 0
        snapshot.facts[fact.id] = .init(level: new, updatedAt: max(now().timeIntervalSince1970, previous + 0.001))
        commit()
    }

    /// Lấy dữ liệu iCloud mới nhất và gộp vào máy này (tự gọi khi máy khác đồng bộ lên).
    func pullFromCloud() {
        guard cloud != nil else { return }
        commit()
    }

    /// Gộp với bản trên iCloud (để không ghi đè thay đổi của máy khác), lưu máy, đẩy lên nếu khác.
    private func commit() {
        let remote = readRemote()
        let merged = remote.map { snapshot.merged(with: $0) } ?? snapshot
        snapshot = merged
        if levels != merged.levels { levels = merged.levels }
        saveLocal()
        if let cloud, merged != remote, let data = try? JSONEncoder().encode(merged) {
            cloud.set(data, forKey: Self.cloudKey)
        }
    }

    private func readRemote() -> ProgressSnapshot? {
        guard let data = cloud?.data(forKey: Self.cloudKey) else { return nil }
        return try? JSONDecoder().decode(ProgressSnapshot.self, from: data)
    }

    private func saveLocal() {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: Self.localKey)
        }
    }

    func stars(for table: Int) -> Int {
        Fact.facts(of: table).map { level($0) }.reduce(0, +) / Fact.multipliers.count
    }

    var totalStars: Int { Fact.tables.map { stars(for: $0) }.reduce(0, +) }

    var masteredCount: Int { levels.values.filter { $0 >= Self.maxLevel }.count }

    /// Xoá thành tích trên mọi máy cùng Apple ID.
    func reset() {
        snapshot = ProgressSnapshot(resetAt: max(now().timeIntervalSince1970, snapshot.resetAt + 0.001))
        commit()
    }

    #if DEBUG
    /// Chỉ để quay video: đặt mức một phép tính trong bộ nhớ (không lưu, không đồng bộ).
    func demoSet(_ fact: Fact, level: Int) { levels[fact.id] = level }
    func demoClear() { levels = [:] }

    /// Mức mẫu của từng phép (dùng chung cho ảnh chụp và video).
    static func demoLevel(table t: Int, multiplier m: Int) -> Int {
        t <= 3 ? 3 : t <= 5 ? (m <= 7 ? 3 : 2) : t == 6 ? (m <= 4 ? 2 : 1) : (m <= 2 ? 1 : 0)
    }

    /// Dữ liệu mẫu để chụp màn hình (chỉ trong bộ nhớ, không lưu, không đồng bộ).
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
