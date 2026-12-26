import Foundation
import Testing
@testable import BangCuuChuong

private func settings(_ tables: Set<Int>,
                      order: PracticeSettings.Order = .random,
                      length: PracticeSettings.Length = .ten,
                      kind: PracticeSettings.Kind = .product,
                      retry: Bool = true) -> PracticeSettings {
    var s = PracticeSettings()
    s.tables = tables
    s.order = order
    s.length = length
    s.kind = kind
    s.retryWrong = retry
    return s
}

private func drain(_ deck: inout QuestionDeck, limit: Int = 500) -> [Question] {
    var out: [Question] = []
    while out.count < limit, let q = deck.next() { out.append(q) }
    return out
}

struct DeckTests {
    @Test func sequentialGoesOneToTen() {
        var deck = QuestionDeck(settings: settings([5], order: .sequential, length: .allOnce), seed: 1)
        let qs = drain(&deck)
        #expect(qs.map(\.fact.multiplier) == Array(1...10))
        #expect(qs.allSatisfy { $0.fact.table == 5 })
    }

    @Test func onlySelectedTablesAppear() {
        var deck = QuestionDeck(settings: settings([3, 7], length: .thirty), seed: 2)
        let qs = drain(&deck)
        #expect(qs.count == 30)
        #expect(Set(qs.map(\.fact.table)) == [3, 7])
    }

    @Test func fixedCountLongerThanTableRepeats() {
        var deck = QuestionDeck(settings: settings([4], length: .twenty), seed: 3)
        #expect(drain(&deck).count == 20)
    }

    @Test func allOnceCoversEveryFactOnce() {
        var deck = QuestionDeck(settings: settings([2, 9], length: .allOnce), seed: 4)
        let qs = drain(&deck)
        #expect(qs.count == 20)
        #expect(Set(qs.map(\.fact)).count == 20)
    }

    @Test func endlessNeverRunsOut() {
        var deck = QuestionDeck(settings: settings([6], length: .endless), seed: 5)
        #expect(deck.total == nil)
        #expect(drain(&deck, limit: 300).count == 300)
    }

    @Test func randomOrderDoesNotRepeatBackToBackAcrossCycles() {
        var deck = QuestionDeck(settings: settings([8], length: .endless), seed: 6)
        let qs = drain(&deck, limit: 200)
        for (a, b) in zip(qs, qs.dropFirst()) { #expect(a.fact != b.fact) }
    }

    @Test(arguments: [QuestionKind.product, .missingMultiplier])
    func choicesAreValid(kind: QuestionKind) {
        var rng = SplitMix64(seed: 7)
        for t in Fact.tables {
            for m in Fact.multipliers {
                let fact = Fact(table: t, multiplier: m)
                let answer = kind == .product ? fact.product : fact.multiplier
                let choices = ChoiceMaker.choices(for: fact, kind: kind, rng: &rng)
                #expect(choices.count == 4)
                #expect(Set(choices).count == 4)
                #expect(choices.contains(answer))
                #expect(choices.allSatisfy { $0 > 0 })
                #expect(choices == choices.sorted())
                if kind == .missingMultiplier { #expect(choices.allSatisfy { (1...10).contains($0) }) }
            }
        }
    }

    @Test func missingKindAsksForMultiplier() {
        var deck = QuestionDeck(settings: settings([7], kind: .missing), seed: 8)
        let q = deck.next()!
        #expect(q.kind == .missingMultiplier)
        #expect(q.answer == q.fact.multiplier)
    }

    @Test func mixedKindUsesBoth() {
        var deck = QuestionDeck(settings: settings([3], length: .thirty, kind: .mixed), seed: 9)
        #expect(Set(drain(&deck).map(\.kind)) == [.product, .missingMultiplier])
    }

    @Test func wrongAnswerIsAskedAgainLater() {
        var deck = QuestionDeck(settings: settings([2], order: .sequential, length: .allOnce), seed: 10)
        let first = deck.next()!
        deck.requeue(first.fact)
        #expect(deck.total == 11)
        let rest = drain(&deck)
        #expect(rest.count == 10)
        #expect(rest[QuestionDeck.retryGap].fact == first.fact)
        #expect(rest[QuestionDeck.retryGap].isRetry)
        #expect(rest.filter(\.isRetry).count == 1)
    }

    @Test func retryCanBeTurnedOff() {
        var deck = QuestionDeck(settings: settings([2], length: .allOnce, retry: false), seed: 11)
        let first = deck.next()!
        deck.requeue(first.fact)
        #expect(deck.total == 10)
        #expect(drain(&deck).count == 9)
    }

    @Test func retriesPerFactAreCapped() {
        var deck = QuestionDeck(settings: settings([2], length: .ten), seed: 12)
        let fact = deck.next()!.fact
        for _ in 0..<5 { deck.requeue(fact) }
        #expect(deck.total == 10 + QuestionDeck.maxRetriesPerFact)
    }

    @Test func customFactsOverrideLength() {
        let facts = [Fact(table: 3, multiplier: 4), Fact(table: 7, multiplier: 8)]
        var deck = QuestionDeck(settings: settings([2], length: .thirty), facts: facts, seed: 13)
        #expect(Set(drain(&deck).map(\.fact)) == Set(facts))
    }

    @Test func oldSettingsJSONStillDecodes() throws {
        let json = #"{"tables":[3,4,42],"order":"sequential","length":"somethingNew"}"#
        let s = try JSONDecoder().decode(PracticeSettings.self, from: Data(json.utf8))
        #expect(s.tables == [3, 4])
        #expect(s.order == .sequential)
        #expect(s.length == .ten)
        #expect(s.retryWrong == true)
    }
}

@MainActor
struct SessionTests {
    @Test func correctAnswerCounts() {
        let session = PracticeSession(settings: settings([5]), seed: 20)
        let q = session.question!
        session.submit(q.answer)
        #expect(session.phase == .correct)
        #expect(session.correctCount == 1)
        #expect(session.streak == 1)
    }

    @Test func wrongAnswerStaysOnQuestionUntilCorrect() {
        let session = PracticeSession(settings: settings([5]), seed: 21)
        session.submit(session.question!.answer)
        session.advance()
        let q = session.question!
        session.submit(q.answer + 1)
        session.submit(q.answer + 2)
        #expect(session.phase == .asking)
        #expect(session.question == q)
        #expect(session.wrongTries == 2)
        #expect(session.eliminated == [q.answer + 1, q.answer + 2])
        #expect(session.wrongTick == 2)
        #expect(session.streak == 0)
        #expect(session.mistakes == [q.fact])
        #expect(session.answeredCount == 2)
        #expect(session.questionNumber == 2)
        #expect(session.total == 11)
        session.submit(q.answer)
        #expect(session.phase == .correct)
        #expect(session.correctCount == 1)  // đúng sau khi sai không tính điểm
        #expect(session.streak == 0)
        session.advance()
        #expect(session.wrongTries == 0)
        #expect(session.eliminated.isEmpty)
    }

    @Test func showAnswerModeMovesOn() {
        var s = settings([5])
        s.tryUntilCorrect = false
        let session = PracticeSession(settings: s, seed: 25)
        let q = session.question!
        session.submit(q.answer + 1)
        #expect(session.phase == .wrong(picked: q.answer + 1))
        #expect(session.mistakes == [q.fact])
    }

    @Test func finishesAfterLastQuestion() {
        let fact = Fact(table: 2, multiplier: 3)
        let session = PracticeSession(settings: settings([2]), facts: [fact], seed: 22)
        session.submit(session.question!.answer)
        session.advance()
        #expect(session.phase == .finished)
        #expect(session.stars == 3)
    }

    @Test func keypadTyping() {
        var s = settings([9], kind: .product)
        s.answerMode = .keypad
        let session = PracticeSession(settings: s, seed: 23)
        let answer = session.question!.answer
        for ch in String(answer) { session.typeDigit(Int(String(ch))!) }
        session.typeDigit(1)
        session.typeDigit(1)
        #expect(session.typed.count <= 3)
        while session.typed != "" { session.backspace() }
        for ch in String(answer) { session.typeDigit(Int(String(ch))!) }
        session.submitTyped()
        #expect(session.phase == .correct)
    }

    @Test func restartWithMistakesOnlyAsksThose() {
        let session = PracticeSession(settings: settings([4], length: .ten, retry: false), seed: 24)
        let q = session.question!
        session.submit(q.answer + 1)
        session.finish()
        session.restart(facts: session.mistakes)
        #expect(session.total == 1)
        #expect(session.question?.fact == q.fact)
        #expect(session.mistakes.isEmpty)
    }
}

@MainActor
struct ProgressTests {
    @Test func levelsAndStars() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let store = ProgressStore(defaults: defaults, cloud: nil)
        let fact = Fact(table: 3, multiplier: 4)
        for _ in 0..<5 { store.record(fact, correct: true) }
        #expect(store.level(fact) == 3)
        store.record(fact, correct: false)
        #expect(store.level(fact) == 2)
        #expect(store.stars(for: 3) == 0)
        for f in Fact.facts(of: 3) { for _ in 0..<3 { store.record(f, correct: true) } }
        #expect(store.stars(for: 3) == 3)
        #expect(ProgressStore(defaults: defaults, cloud: nil).stars(for: 3) == 3)
        store.reset()
        #expect(store.totalStars == 0)
    }
}

struct VietnameseNumberTests {
    @Test(arguments: [
        ("chín", 9), ("Chín.", 9), ("mười", 10), ("mười lăm", 15), ("mười một", 11),
        ("hai mươi", 20), ("hai mươi bốn", 24), ("hai mươi tư", 24), ("ba mươi mốt", 31),
        ("bốn mươi lăm", 45), ("năm mươi", 50), ("bảy mươi hai", 72), ("tám mốt", 81),
        ("bốn lăm", 45), ("chín mươi", 90), ("một trăm", 100), ("một trăm linh năm", 105),
        ("24", 24), ("Kết quả là 36", 36), ("ba nhân ba bằng chín", 9), ("năm nhân sáu bằng ba mươi", 30),
    ])
    func parses(text: String, expected: Int) {
        #expect(VietnameseNumber.lastNumber(in: text) == expected)
    }

    @Test func noNumber() {
        #expect(VietnameseNumber.lastNumber(in: "con không biết") == nil)
        #expect(VietnameseNumber.lastNumber(in: "") == nil)
        // Chữ sai dấu đứng một mình không phải là số
        #expect(VietnameseNumber.lastNumber(in: "để sau nhé") == nil)
        #expect(VietnameseNumber.lastNumber(in: "bà ơi") == nil)
    }

    @Test func wordsMatchReadings() {
        #expect(VietnameseNumber.words(36) == "ba mươi sáu")
        #expect(VietnameseNumber.words(21) == "hai mươi mốt")
        #expect(VietnameseNumber.words(15) == "mười lăm")
        #expect(VietnameseNumber.words(24) == "hai mươi tư")
        for n in 1...100 { #expect(VietnameseNumber.lastNumber(in: VietnameseNumber.words(n)) == n) }
    }
}

// MARK: - Đồng bộ iCloud

/// iCloud giả: các "máy" dùng chung một kho trong bộ nhớ.
private final class FakeCloud: CloudKeyValueStore {
    var store: [String: Any] = [:]
    func data(forKey key: String) -> Data? { store[key] as? Data }
    func set(_ value: Any?, forKey key: String) { store[key] = value }
    func synchronize() -> Bool { true }
}

/// Đồng hồ giả để thứ tự cập nhật rõ ràng.
@MainActor private final class Clock {
    var t: Double = 1_800_000_000
    func tick() -> Date { t += 10; return Date(timeIntervalSince1970: t) }
}

@MainActor
struct SyncTests {
    private func device(_ cloud: FakeCloud?, _ clock: Clock) -> ProgressStore {
        ProgressStore(defaults: UserDefaults(suiteName: "sync.\(UUID().uuidString)")!, cloud: cloud, now: { clock.tick() })
    }
    private let a = Fact(table: 3, multiplier: 4)
    private let b = Fact(table: 7, multiplier: 8)

    @Test func mergeKeepsNewestPerFactAndDropsBeforeReset() {
        let x = ProgressSnapshot(facts: ["3x4": .init(level: 3, updatedAt: 10), "7x8": .init(level: 1, updatedAt: 50)], resetAt: 0)
        let y = ProgressSnapshot(facts: ["3x4": .init(level: 1, updatedAt: 20), "2x2": .init(level: 2, updatedAt: 5)], resetAt: 30)
        let m = x.merged(with: y)
        #expect(m.resetAt == 30)
        #expect(m.levels == ["7x8": 1])
        #expect(x.merged(with: y) == y.merged(with: x))
    }

    @Test func progressAppearsOnSecondDevice() {
        let cloud = FakeCloud(), clock = Clock()
        let ipad = device(cloud, clock)
        for _ in 0..<3 { ipad.record(a, correct: true) }
        let iphone = device(cloud, clock)
        #expect(iphone.level(a) == 3)
        iphone.record(a, correct: false)
        ipad.pullFromCloud()
        #expect(ipad.level(a) == 2)
    }

    @Test func concurrentChangesOnDifferentFactsAreBothKept() {
        let cloud = FakeCloud(), clock = Clock()
        let ipad = device(cloud, clock), iphone = device(cloud, clock)
        ipad.record(a, correct: true)
        iphone.record(b, correct: true)   // chưa kéo dữ liệu của iPad về
        ipad.pullFromCloud()
        #expect(ipad.level(a) == 1 && ipad.level(b) == 1)
        #expect(iphone.level(a) == 1 && iphone.level(b) == 1)
    }

    @Test func resetSyncsButLaterProgressSurvives() {
        let cloud = FakeCloud(), clock = Clock()
        let ipad = device(cloud, clock), iphone = device(cloud, clock)
        ipad.record(a, correct: true)
        iphone.pullFromCloud()
        iphone.reset()
        iphone.record(b, correct: true)
        ipad.pullFromCloud()
        #expect(ipad.level(a) == 0)
        #expect(ipad.level(b) == 1)
        #expect(ipad.totalStars == 0)
    }

    @Test func legacyDataIsMigratedAndYieldsToNewerCloudData() {
        let cloud = FakeCloud(), clock = Clock()
        let other = device(cloud, clock)
        other.record(a, correct: true)                       // máy khác: 3x4 = 1 (mới)
        let defaults = UserDefaults(suiteName: "legacy.\(UUID().uuidString)")!
        defaults.set(["3x4": 3, "7x8": 2], forKey: "factLevels.v1") // dữ liệu bản 1.0.0 trên máy này
        let upgraded = ProgressStore(defaults: defaults, cloud: cloud, now: { clock.tick() })
        #expect(upgraded.level(a) == 1)
        #expect(upgraded.level(b) == 2)
        #expect(defaults.object(forKey: "factLevels.v1") == nil)
        other.pullFromCloud()
        #expect(other.level(b) == 2)
    }

    @Test func worksWithoutICloud() {
        let clock = Clock()
        let defaults = UserDefaults(suiteName: "local.\(UUID().uuidString)")!
        let store = ProgressStore(defaults: defaults, cloud: nil, now: { clock.tick() })
        store.record(a, correct: true)
        #expect(ProgressStore(defaults: defaults, cloud: nil).level(a) == 1)
    }
}

// MARK: - Thi đấu & xếp hạng

struct ChallengeTests {
    @Test func personalAndWeeklyBests() {
        var book = ChallengeBook()
        let first = book.record(table: 7, time: 1500, week: 3)
        #expect(first.isPersonalBest && first.isWeeklyBest && first.previousBest == nil)
        let slower = book.record(table: 7, time: 1700, week: 3)
        #expect(!slower.isPersonalBest && !slower.isWeeklyBest && slower.previousBest == 1500)
        let faster = book.record(table: 7, time: 1400, week: 3)
        #expect(faster.isPersonalBest && book.best[7] == 1400)
        // Sang tuần mới: kỷ lục tuần làm lại từ đầu, kỷ lục mọi thời điểm giữ nguyên
        let nextWeek = book.record(table: 7, time: 1600, week: 4)
        #expect(!nextWeek.isPersonalBest && nextWeek.isWeeklyBest)
        #expect(book.best[7] == 1400 && book.weekBest(table: 7, week: 4) == 1600)
        #expect(book.weekBest(table: 7, week: 5) == nil)
    }

    @Test func totalNeedsAllNineTables() {
        var book = ChallengeBook()
        for t in 1...8 { _ = book.record(table: t, time: 1000 + t, week: 0) }
        #expect(book.total == nil && book.completedTables == 8)
        let last = book.record(table: 9, time: 1009, week: 0)
        #expect(last.total == (1...9).map { 1000 + $0 }.reduce(0, +))
        #expect(last.weeklyTotal == last.total)
        _ = book.record(table: 1, time: 900, week: 1)       // tuần mới mới có 1 bảng
        #expect(book.weeklyTotal(week: 1) == nil)
        #expect(book.total == (1...9).map { 1000 + $0 }.reduce(0, +) - 1001 + 900)
    }

    @Test func submissionsIncludeTotalsOnlyWhenComplete() {
        var book = ChallengeBook()
        let o = book.record(table: 3, time: 1234, week: 0)
        let ids = ChallengeStore.submissions(table: 3, outcome: o).map(\.id)
        #expect(ids == [Leaderboards.table(3, weekly: false), Leaderboards.table(3, weekly: true)])
        for t in [1, 2, 4, 5, 6, 7, 8] { _ = book.record(table: t, time: 1000, week: 0) }
        let full = book.record(table: 9, time: 1000, week: 0)
        #expect(ChallengeStore.submissions(table: 9, outcome: full).map(\.id).contains(Leaderboards.total(weekly: true)))
    }

    @Test func formatting() {
        #expect(RaceTime.format(1234) == "12,34 giây")
        #expect(RaceTime.format(507) == "5,07 giây")
        #expect(RaceTime.format(12512) == "2:05,12")
        #expect(RaceTime.centiseconds(12.344) == 1234)
        #expect(Leaderboards.table(7, weekly: true) == "vn.hoanggia.bangcuuchuong.tuan.bang7")
        #expect(Leaderboards.total(weekly: false) == "vn.hoanggia.bangcuuchuong.tong")
    }

    @Test func weekStartsMondayMidnightVietnam() {
        let anchor = Leaderboards.weekAnchor
        #expect(Leaderboards.weekIndex(anchor) == 0)
        #expect(Leaderboards.weekIndex(anchor.addingTimeInterval(-1)) == -1)
        #expect(Leaderboards.weekIndex(anchor.addingTimeInterval(7 * 86400 - 1)) == 0)
        #expect(Leaderboards.weekIndex(anchor.addingTimeInterval(7 * 86400)) == 1)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let c = cal.dateComponents([.weekday, .hour, .minute], from: anchor)
        #expect(c.weekday == 2 && c.hour == 0 && c.minute == 0)   // thứ Hai 00:00
    }
}

@MainActor
struct ChallengeSessionTests {
    @Test(arguments: [ChallengeMode.voice, .keypad])
    func challengeWaitsForCorrectAnswerThenMovesOn(mode: ChallengeMode) {
        let session = PracticeSession(settings: ChallengeView.settings(for: 7, mode: mode), seed: 30, advanceDelay: .milliseconds(1))
        var asked: Set<Int> = []
        var n = 0
        while session.phase != .finished, let q = session.question {
            asked.insert(q.fact.multiplier)
            #expect(q.fact.table == 7 && q.kind == .product)
            n += 1
            if n.isMultiple(of: 4) {
                session.submit(q.answer + 1)                    // sai: vẫn ở câu này
                #expect(session.phase == .asking && session.question == q)
            }
            session.submit(q.answer)
            #expect(session.phase == .correct)
            session.advance()
        }
        #expect(asked == Set(1...10))
        #expect(session.answeredCount == 10 && session.correctCount == 8)
        #expect(session.lastCorrectAt != nil)
    }
}

struct VoiceAnswerParsingTests {
    @Test(arguments: [
        ("năm mươi sáu", [56]), ("bảy nhân tám bằng năm mươi sáu", [56]), ("7 nhân 8 bằng 56", [56]),
        ("hai mươi tư ba mươi", [24, 30]), ("chín", [9]), ("mười lăm mười tám", [15, 18]),
    ])
    func answersSkipOperands(text: String, expected: [Int]) {
        #expect(VietnameseNumber.answers(in: text) == expected)
    }

    @Test(arguments: [
        ("năm mươi sáu", true), ("mười lăm", true), ("56", true), ("hai mươi tư", true),
        ("chín", false), ("hai mươi", false), ("mười", false), ("5", false), ("", true),
    ])
    func settledNumbers(text: String, settled: Bool) {
        #expect(VietnameseNumber.lastIsSettled(in: text) == settled)
    }
}

// MARK: - Nhận đáp án hai chữ số bằng giọng nói (lỗi "mười tám" bị nhận thành 10)

struct TwoDigitVoiceTests {
    /// Cách đọc số trong bảng cửu chương (có cả biến thể "tư"/"bốn", "mốt"/"một", "lăm"/"năm").
    static func readings(_ n: Int) -> [[String]] {
        let units = ["", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín"]
        if n < 10 { return [[units[n]]] }
        if n == 10 { return [["mười"]] }
        let tens = n / 10, unit = n % 10
        let head: [String] = tens == 1 ? ["mười"] : [units[tens], "mươi"]
        if unit == 0 { return [head] }
        var tails = [units[unit]]
        if unit == 5 { tails = ["lăm"] }
        if unit == 1 && tens >= 2 { tails = ["mốt", "một"] }
        if unit == 4 && tens >= 2 { tails = ["tư", "bốn"] }
        return tails.map { head + [$0] }
    }

    @Test func everyProductInTheTablesIsHeardCorrectly() {
        for t in 1...9 {
            for m in 1...10 {
                let p = t * m
                for words in Self.readings(p) {
                    // Từng bước chữ trả về giữa chừng: không được chấm (sai) vội
                    for k in 1..<words.count {
                        let partial = words.prefix(k).joined(separator: " ")
                        guard let heard = VietnameseNumber.answers(in: partial).last else { continue }
                        let d = AnswerJudge.decide(heard: heard, expected: p,
                                                   settled: VietnameseNumber.lastIsSettled(in: partial), final: false)
                        #expect(d != .accept, "\(t)×\(m): mới nghe \"\(partial)\" đã chốt \(heard)")
                    }
                    // Đọc xong: nhận đúng đáp án
                    let full = words.joined(separator: " ")
                    #expect(VietnameseNumber.answers(in: full).last == p, "\(t)×\(m): \"\(full)\"")
                    #expect(AnswerJudge.decide(heard: p, expected: p, settled: true, final: false) == .accept)
                }
            }
        }
    }

    @Test(arguments: [
        ("Mười 8", 18), ("mười 8", 18), ("10 8", 18), ("20 4", 24), ("Hai mươi 4", 24), ("Chín mươi", 90),
        ("Mười tám.", 18), ("18", 18), ("Năm mươi 6", 56), ("mười | tám", 18),
        // Cách iOS ghi lại lời nói: chữ số lẫn chữ, nhầm dấu, nói tắt
        ("3 mươi 6", 36), ("30 6", 36), ("3 6", 36), ("ba mười sáu", 36), ("Ba Mươi Sáu", 36),
        ("bà mươi sáu", 36), ("ba mươi sau", 36), ("băm sáu", 36), ("ba sáu", 36),
        ("năm sáu", 56), ("5 6", 56), ("nam mươi sáu", 56), ("năm mười sáu", 56),
        ("hăm tư", 24), ("hai tư", 24), ("4 mươi 2", 42), ("bốn mười hai", 42),
        ("tam mươi mốt", 81), ("chín mươi", 90), ("6 mươi 3", 63), ("7 mươi 2", 72),
    ])
    func mixedWordsAndDigits(text: String, expected: Int) {
        #expect(VietnameseNumber.answers(in: text).last == expected)
    }

    @Test func prefixesOfTheExpectedAnswer() {
        #expect(AnswerJudge.isSpokenPrefix(10, of: 18))
        #expect(AnswerJudge.isSpokenPrefix(2, of: 24) && AnswerJudge.isSpokenPrefix(20, of: 24))
        #expect(AnswerJudge.isSpokenPrefix(9, of: 90))
        #expect(!AnswerJudge.isSpokenPrefix(18, of: 18))
        #expect(!AnswerJudge.isSpokenPrefix(19, of: 18))
        #expect(!AnswerJudge.isSpokenPrefix(20, of: 20))
        // Sai hẳn (không phải phần đầu) thì vẫn chấm, không chờ 1,3 giây
        #expect(AnswerJudge.decide(heard: 19, expected: 18, settled: true, final: false) == .accept)
        #expect(AnswerJudge.decide(heard: 10, expected: 18, settled: false, final: true) == .accept)
    }
}

// MARK: - Mọi câu app có thể đọc đều có giọng thu sẵn

struct VoiceCoverageTests {
    /// Sinh câu hỏi thật từ bộ đề với mọi kiểu luyện tập (xuôi, ngược, trộn; lần lượt, xáo trộn; cả 9 bảng)
    /// và kiểm tra câu hỏi lẫn câu đọc đáp án đều có tệp âm thanh.
    @Test func everyPracticeLineHasAClip() {
        var lines = Set<String>()
        for kind in PracticeSettings.Kind.allCases {
            for order in PracticeSettings.Order.allCases {
                for seed in 1...5 {
                    var deck = QuestionDeck(settings: settings(Set(Fact.tables), order: order, length: .allOnce, kind: kind),
                                            seed: UInt64(seed))
                    for q in drain(&deck) {
                        lines.insert(q.spokenPrompt)
                        lines.insert(q.fact.spoken)
                    }
                }
            }
        }
        // Màn Học: đọc từng phép và "Đọc cả bảng"
        for t in Fact.tables { for f in Fact.facts(of: t) { lines.insert(f.spoken) } }
        lines.insert(VoiceClips.wrongText)

        let missing = lines.filter { VoiceClips.url(for: $0) == nil }.sorted()
        #expect(missing.isEmpty, "Câu chưa có giọng thu sẵn: \(missing.prefix(10))")
        #expect(lines.count == 9 * 10 * 3 + 1)
    }
}
