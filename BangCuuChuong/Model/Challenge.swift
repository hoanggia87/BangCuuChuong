import Foundation
import Observation

/// Mã các bảng xếp hạng Game Center (tạo trên App Store Connect bằng tools/asc/setup_game_center.mjs).
enum Leaderboards {
    static let prefix = "vn.hoanggia.bangcuuchuong"

    static func table(_ n: Int, weekly: Bool) -> String { "\(prefix).\(weekly ? "tuan." : "")bang\(n)" }
    static func total(weekly: Bool) -> String { "\(prefix).\(weekly ? "tuan." : "")tong" }

    /// Mốc tuần: thứ Hai 21/12/2026 00:00 giờ Việt Nam (= 20/12 17:00 UTC), trùng lịch lặp 7 ngày của Game Center.
    static let weekAnchor = Date(timeIntervalSince1970: 1_797_786_000)
    static let weekLength: TimeInterval = 7 * 24 * 3600

    static func weekIndex(_ date: Date) -> Int {
        Int((date.timeIntervalSince(weekAnchor) / weekLength).rounded(.down))
    }
}

/// Thời gian tính bằng phần trăm giây (đơn vị Game Center dùng cho kiểu "ELAPSED_TIME_CENTISECOND").
enum RaceTime {
    static func centiseconds(_ seconds: TimeInterval) -> Int { max(1, Int((seconds * 100).rounded())) }

    /// "12,34 giây" hoặc "2:05,12".
    static func format(_ centis: Int) -> String {
        let minutes = centis / 6000
        let seconds = (centis % 6000) / 100
        let hundredths = centis % 100
        if minutes == 0 { return String(format: "%d,%02d giây", seconds, hundredths) }
        return String(format: "%d:%02d,%02d", minutes, seconds, hundredths)
    }
}

/// Kỷ lục thi đấu trên máy: thời gian tốt nhất mỗi bảng (mọi thời điểm và trong tuần).
struct ChallengeBook: Codable, Equatable, Sendable {
    var best: [Int: Int] = [:]          // bảng → phần trăm giây
    var weekIndex: Int = .min
    var weekBest: [Int: Int] = [:]

    struct Outcome: Equatable, Sendable {
        let time: Int
        let previousBest: Int?
        let isPersonalBest: Bool
        let isWeeklyBest: Bool
        /// Tổng 9 kỷ lục (nil nếu chưa đủ 9 bảng).
        let total: Int?
        let weeklyTotal: Int?
    }

    static let tables = Array(1...9)

    mutating func roll(to week: Int) {
        if week != weekIndex {
            weekIndex = week
            weekBest = [:]
        }
    }

    mutating func record(table: Int, time: Int, week: Int) -> Outcome {
        roll(to: week)
        let previous = best[table]
        let isBest = previous.map { time < $0 } ?? true
        if isBest { best[table] = time }
        let isWeekly = weekBest[table].map { time < $0 } ?? true
        if isWeekly { weekBest[table] = time }
        return Outcome(time: time, previousBest: previous, isPersonalBest: isBest, isWeeklyBest: isWeekly,
                       total: total, weeklyTotal: weeklyTotal(week: week))
    }

    var total: Int? { Self.sum(best) }

    func weeklyTotal(week: Int) -> Int? { week == weekIndex ? Self.sum(weekBest) : nil }

    func weekBest(table: Int, week: Int) -> Int? { week == weekIndex ? weekBest[table] : nil }

    /// Số bảng đã có kỷ lục (để biết còn thiếu bao nhiêu bảng cho bảng tổng).
    var completedTables: Int { Self.tables.filter { best[$0] != nil }.count }

    private static func sum(_ times: [Int: Int]) -> Int? {
        let values = tables.compactMap { times[$0] }
        return values.count == tables.count ? values.reduce(0, +) : nil
    }
}

@MainActor @Observable
final class ChallengeStore {
    private(set) var book: ChallengeBook
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    private static let key = "challengeBook.v1"

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(ChallengeBook.self, from: data) {
            book = saved
        } else {
            book = ChallengeBook()
        }
    }

    var currentWeek: Int { Leaderboards.weekIndex(now()) }

    func best(_ table: Int) -> Int? { book.best[table] }
    func weekBest(_ table: Int) -> Int? { book.weekBest(table: table, week: currentWeek) }
    var total: Int? { book.total }
    var weeklyTotal: Int? { book.weeklyTotal(week: currentWeek) }

    func record(table: Int, time: Int) -> ChallengeBook.Outcome {
        let outcome = book.record(table: table, time: time, week: currentWeek)
        if let data = try? JSONEncoder().encode(book) { defaults.set(data, forKey: Self.key) }
        return outcome
    }

    /// Mọi kỷ lục trên máy (gửi lại khi vừa đăng nhập Game Center hoặc lần trước gửi lỗi).
    func allSubmissions() -> [(id: String, score: Int)] {
        var out: [(String, Int)] = []
        for table in ChallengeBook.tables {
            if let best = best(table) { out.append((Leaderboards.table(table, weekly: false), best)) }
            if let week = weekBest(table) { out.append((Leaderboards.table(table, weekly: true), week)) }
        }
        if let total { out.append((Leaderboards.total(weekly: false), total)) }
        if let weeklyTotal { out.append((Leaderboards.total(weekly: true), weeklyTotal)) }
        return out
    }

    /// Những bảng xếp hạng cần gửi điểm sau một lượt thi (Game Center tự giữ điểm tốt nhất).
    nonisolated static func submissions(table: Int, outcome: ChallengeBook.Outcome) -> [(id: String, score: Int)] {
        var out: [(String, Int)] = [(Leaderboards.table(table, weekly: false), outcome.time),
                                   (Leaderboards.table(table, weekly: true), outcome.time)]
        if let total = outcome.total { out.append((Leaderboards.total(weekly: false), total)) }
        if let weekly = outcome.weeklyTotal { out.append((Leaderboards.total(weekly: true), weekly)) }
        return out
    }
}
