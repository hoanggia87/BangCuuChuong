import Foundation

struct PracticeSettings: Codable, Hashable, Sendable {
    enum Order: String, Codable, CaseIterable, Sendable { case sequential, random }
    enum Length: String, Codable, CaseIterable, Sendable { case ten, twenty, thirty, allOnce, endless }
    enum Kind: String, Codable, CaseIterable, Sendable { case product, missing, mixed }
    enum AnswerMode: String, Codable, CaseIterable, Sendable { case choices, keypad, voice }

    var tables: Set<Int> = [2]
    var order: Order = .random
    var length: Length = .ten
    var kind: Kind = .product
    /// Mặc định nói đáp án (máy không hỗ trợ tiếng Việt thì màn cài đặt tự đổi sang chọn đáp án).
    var answerMode: AnswerMode = .voice
    /// 0 = không đếm giờ.
    var secondsPerQuestion: Int = 0
    /// Sai thì người học làm lại ngay câu đó cho đến khi đúng (tắt: hiện đáp án rồi qua câu).
    var tryUntilCorrect: Bool = true
    var retryWrong: Bool = true
    var readAloud: Bool = false

    static let timerOptions = [0, 15, 10, 5]

    var summary: String {
        let list = tables.sorted().map(String.init).joined(separator: ", ")
        let count: String = switch length {
        case .ten: "10 câu"
        case .twenty: "20 câu"
        case .thirty: "30 câu"
        case .allOnce: "\(tables.count * 10) câu"
        case .endless: "không giới hạn"
        }
        return "Bảng \(list) • \(count) • \(order == .random ? "xáo trộn" : "lần lượt")"
    }
}

// Giải mã "mềm": bản cài đặt cũ thiếu khóa mới vẫn đọc được.
extension PracticeSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PracticeSettings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        tables = value(.tables, d.tables).filter { (1...9).contains($0) }
        order = value(.order, d.order)
        length = value(.length, d.length)
        kind = value(.kind, d.kind)
        answerMode = value(.answerMode, d.answerMode)
        secondsPerQuestion = value(.secondsPerQuestion, d.secondsPerQuestion)
        tryUntilCorrect = value(.tryUntilCorrect, d.tryUntilCorrect)
        retryWrong = value(.retryWrong, d.retryWrong)
        readAloud = value(.readAloud, d.readAloud)
    }
}
