import Foundation

/// Hàng đợi câu hỏi của một lượt luyện tập.
struct QuestionDeck: Sendable {
    struct Pending: Sendable, Equatable {
        let fact: Fact
        let isRetry: Bool
    }

    /// Hỏi lại câu sai sau bao nhiêu câu khác.
    static let retryGap = 3
    /// Một phép tính bị hỏi lại tối đa bấy nhiêu lần trong một lượt.
    static let maxRetriesPerFact = 2

    let settings: PracticeSettings
    let baseFacts: [Fact]
    private(set) var pending: [Pending] = []
    /// nil = luyện không giới hạn.
    private(set) var plannedCount: Int?
    private(set) var retriesAdded = 0
    private var retryCounts: [Fact: Int] = [:]
    private var rng: SplitMix64
    private var nextID = 0
    private var lastIssued: Fact?

    init(settings: PracticeSettings, facts customFacts: [Fact]? = nil, seed: UInt64? = nil) {
        self.settings = settings
        self.rng = seed.map { SplitMix64(seed: $0) } ?? SplitMix64()
        if let customFacts, !customFacts.isEmpty {
            baseFacts = customFacts
            plannedCount = customFacts.count
        } else {
            let tables = settings.tables.filter { (1...9).contains($0) }.sorted()
            baseFacts = (tables.isEmpty ? [2] : tables).flatMap(Fact.facts(of:))
            switch settings.length {
            case .ten: plannedCount = 10
            case .twenty: plannedCount = 20
            case .thirty: plannedCount = 30
            case .allOnce: plannedCount = baseFacts.count
            case .endless: plannedCount = nil
            }
        }
        if let n = plannedCount {
            while pending.count < n { appendCycle() }
            pending = Array(pending.prefix(n))
        } else {
            appendCycle()
        }
    }

    /// Tổng số câu của lượt (kể cả câu hỏi lại); nil nếu không giới hạn.
    var total: Int? { plannedCount.map { $0 + retriesAdded } }

    mutating func next() -> Question? {
        if pending.isEmpty {
            guard plannedCount == nil else { return nil }
            appendCycle()
        }
        let item = pending.removeFirst()
        lastIssued = item.fact
        let kind: QuestionKind = switch settings.kind {
        case .product: .product
        case .missing: .missingMultiplier
        case .mixed: Bool.random(using: &rng) ? .product : .missingMultiplier
        }
        nextID += 1
        let choices = ChoiceMaker.choices(for: item.fact, kind: kind, rng: &rng)
        return Question(id: nextID, fact: item.fact, kind: kind, isRetry: item.isRetry, choices: choices)
    }

    /// Đưa câu làm sai vào lại hàng đợi, hỏi lại sau vài câu.
    mutating func requeue(_ fact: Fact) {
        guard settings.retryWrong else { return }
        let used = retryCounts[fact, default: 0]
        guard used < Self.maxRetriesPerFact else { return }
        retryCounts[fact] = used + 1
        if plannedCount == nil && pending.count < Self.retryGap { appendCycle() }
        pending.insert(Pending(fact: fact, isRetry: true), at: min(Self.retryGap, pending.count))
        if plannedCount != nil { retriesAdded += 1 }
    }

    private mutating func appendCycle() {
        var cycle = baseFacts
        if settings.order == .random {
            cycle.shuffle(using: &rng)
            if cycle.count > 1, let last = pending.last?.fact ?? lastIssued, cycle.first == last {
                cycle.swapAt(0, cycle.count - 1)
            }
        }
        pending += cycle.map { Pending(fact: $0, isRetry: false) }
    }
}
