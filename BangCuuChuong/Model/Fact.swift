import Foundation

/// Một phép nhân trong bảng cửu chương, ví dụ 5 × 3.
struct Fact: Hashable, Codable, Identifiable, Sendable {
    let table: Int
    let multiplier: Int

    var product: Int { table * multiplier }
    var id: String { "\(table)x\(multiplier)" }

    /// Câu đọc tiếng Việt: "5 nhân 3 bằng 15".
    var spoken: String { "\(table) nhân \(multiplier) bằng \(product)" }

    static let tables = Array(1...9)
    static let multipliers = Array(1...10)

    static func facts(of table: Int) -> [Fact] {
        multipliers.map { Fact(table: table, multiplier: $0) }
    }
}

enum QuestionKind: String, Codable, Sendable {
    /// 5 × 3 = ?
    case product
    /// 5 × ? = 15
    case missingMultiplier
}

struct Question: Identifiable, Equatable, Sendable {
    let id: Int
    let fact: Fact
    let kind: QuestionKind
    let isRetry: Bool
    let choices: [Int]

    var answer: Int { kind == .product ? fact.product : fact.multiplier }

    var spokenPrompt: String {
        switch kind {
        case .product: "\(fact.table) nhân \(fact.multiplier) bằng mấy?"
        case .missingMultiplier: "\(fact.table) nhân mấy bằng \(fact.product)?"
        }
    }
}

/// Bộ sinh số ngẫu nhiên có seed, để test lặp lại được.
struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }
    init() { state = UInt64.random(in: .min ... .max) }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Sinh 4 đáp án cho chế độ "Chọn đáp án": đáp án nhiễu là những lỗi trẻ hay nhầm
/// (lệch một lần bảng, lệch 1–2 đơn vị, đảo chữ số).
enum ChoiceMaker {
    static func choices(for fact: Fact, kind: QuestionKind, count: Int = 4, rng: inout SplitMix64) -> [Int] {
        let answer = kind == .product ? fact.product : fact.multiplier
        let valid: ClosedRange<Int> = kind == .product ? 1...100 : 1...10
        let t = fact.table, m = fact.multiplier, p = fact.product

        let near: [Int]
        let far: [Int]
        switch kind {
        case .product:
            near = [p + t, p - t, p + m, p - m]
            var others = [p + 1, p - 1, p + 2, p - 2, p + 10, p - 10]
            if p >= 10, p % 10 != 0, let reversed = Int(String(String(p).reversed())) { others.append(reversed) }
            far = others
        case .missingMultiplier:
            near = [m - 1, m + 1]
            far = [m - 2, m + 2, m - 3, m + 3, m + 4]
        }

        let shuffledNear = near.shuffled(using: &rng)
        let ordered = Array(shuffledNear.prefix(2)) + far.shuffled(using: &rng) + Array(shuffledNear.dropFirst(2))

        var seen: Set<Int> = [answer]
        var picks: [Int] = []
        for value in ordered where picks.count < count - 1 && valid.contains(value) && !seen.contains(value) {
            seen.insert(value)
            picks.append(value)
        }
        while picks.count < count - 1 {
            let value = Int.random(in: valid, using: &rng)
            if seen.insert(value).inserted { picks.append(value) }
        }
        return (picks + [answer]).sorted()
    }
}
