import Foundation

/// Tiến độ học có mốc thời gian cho từng phép tính, để gộp dữ liệu giữa các máy
/// (cùng Apple ID, qua iCloud). Phép nào được cập nhật sau thì thắng; "Xoá thành tích"
/// ghi lại thời điểm xoá để mọi dữ liệu cũ hơn bị bỏ trên mọi máy.
struct ProgressSnapshot: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable {
        var level: Int
        /// Giây kể từ 1970.
        var updatedAt: Double
    }

    var facts: [String: Entry] = [:]
    /// Thời điểm "Xoá thành tích" gần nhất (0 = chưa xoá lần nào).
    var resetAt: Double = 0

    var levels: [String: Int] { facts.mapValues(\.level) }

    func merged(with other: ProgressSnapshot) -> ProgressSnapshot {
        var out = ProgressSnapshot(resetAt: max(resetAt, other.resetAt))
        for key in Set(facts.keys).union(other.facts.keys) {
            let newest = [facts[key], other.facts[key]]
                .compactMap { $0 }
                .max { ($0.updatedAt, $0.level) < ($1.updatedAt, $1.level) }
            if let newest, newest.updatedAt > out.resetAt { out.facts[key] = newest }
        }
        return out
    }
}

/// Kho key-value trên iCloud. Bản thật là `NSUbiquitousKeyValueStore`; test dùng bản giả trong bộ nhớ.
protocol CloudKeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
    @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: CloudKeyValueStore {}
