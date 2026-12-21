import Foundation
import Observation

/// Trạng thái một lượt luyện tập: mỗi lần một câu.
@MainActor @Observable
final class PracticeSession: Identifiable {
    enum Phase: Equatable {
        case asking
        case correct
        /// picked == nil nghĩa là hết giờ.
        case wrong(picked: Int?)
        case finished
    }

    let settings: PracticeSettings
    private(set) var customFacts: [Fact]?
    private var deck: QuestionDeck
    private(set) var question: Question?
    private(set) var phase: Phase = .asking
    private(set) var answeredCount = 0
    private(set) var correctCount = 0
    private(set) var streak = 0
    private(set) var bestStreak = 0
    /// Các phép tính người học làm sai trong lượt, theo thứ tự gặp.
    private(set) var mistakes: [Fact] = []
    private(set) var typed = ""
    /// Số lần sai ở câu hiện tại (chế độ thử lại đến khi đúng).
    private(set) var wrongTries = 0
    /// Các đáp án người học đã chọn sai ở câu hiện tại.
    private(set) var eliminated: Set<Int> = []
    /// Tăng mỗi lần người học trả lời sai nhưng vẫn ở lại câu đó, để giao diện rung + báo.
    private(set) var wrongTick = 0
    private(set) var secondsLeft = 0
    private(set) var startedAt = Date()
    private(set) var finishedAt: Date?
    /// Lúc trả lời đúng gần nhất (lượt thi tính giờ đến câu đúng cuối cùng).
    private(set) var lastCorrectAt: Date?

    @ObservationIgnored var onAnswer: (@MainActor (Fact, Bool) -> Void)?
    @ObservationIgnored private var timerTask: Task<Void, Never>?
    @ObservationIgnored private var advanceTask: Task<Void, Never>?
    @ObservationIgnored private let seed: UInt64?
    @ObservationIgnored private let advanceDelay: Duration

    init(settings: PracticeSettings, facts: [Fact]? = nil, seed: UInt64? = nil, advanceDelay: Duration = .milliseconds(900)) {
        self.settings = settings
        self.customFacts = facts
        self.seed = seed
        self.advanceDelay = advanceDelay
        self.deck = QuestionDeck(settings: settings, facts: facts, seed: seed)
        advance()
    }

    var total: Int? { deck.total }
    var questionNumber: Int { answeredCount + (phase == .asking && wrongTries == 0 ? 1 : 0) }
    var duration: TimeInterval { (finishedAt ?? Date()).timeIntervalSince(startedAt) }

    var stars: Int {
        guard answeredCount > 0 else { return 0 }
        let ratio = Double(correctCount) / Double(answeredCount)
        return ratio >= 0.9 ? 3 : ratio >= 0.7 ? 2 : 1
    }

    func advance() {
        guard phase != .finished else { return }
        advanceTask?.cancel()
        typed = ""
        wrongTries = 0
        eliminated = []
        if let next = deck.next() {
            question = next
            phase = .asking
            startTimer()
        } else {
            finish()
        }
    }

    /// Điểm, sao và mức thuộc chỉ tính theo lần trả lời đầu tiên của mỗi câu.
    func submit(_ value: Int) {
        guard phase == .asking, let q = question else { return }
        let firstAttempt = wrongTries == 0
        if value == q.answer {
            timerTask?.cancel()
            if firstAttempt {
                answeredCount += 1
                correctCount += 1
                streak += 1
                bestStreak = max(bestStreak, streak)
                onAnswer?(q.fact, true)
            }
            phase = .correct
            lastCorrectAt = Date()
            scheduleAdvance()
        } else if settings.tryUntilCorrect {
            if firstAttempt {
                answeredCount += 1
                noteMistake(q)
            }
            wrongTries += 1
            eliminated.insert(value)
            typed = ""
            wrongTick += 1
        } else {
            timerTask?.cancel()
            answeredCount += 1
            noteMistake(q)
            phase = .wrong(picked: value)
        }
    }

    func typeDigit(_ digit: Int) {
        guard phase == .asking, typed.count < 3 else { return }
        if typed == "0" { typed = "" }
        typed += String(digit)
    }

    func backspace() {
        guard phase == .asking, !typed.isEmpty else { return }
        typed.removeLast()
    }

    func submitTyped() {
        guard let value = Int(typed) else { return }
        submit(value)
    }

    func finish() {
        timerTask?.cancel()
        advanceTask?.cancel()
        finishedAt = Date()
        phase = .finished
    }

    /// Chơi lại; truyền danh sách phép tính để chỉ luyện những câu đó (ví dụ câu sai).
    func restart(facts: [Fact]?) {
        timerTask?.cancel()
        advanceTask?.cancel()
        customFacts = facts
        deck = QuestionDeck(settings: settings, facts: facts, seed: seed.map { $0 &+ 1 })
        answeredCount = 0
        correctCount = 0
        streak = 0
        bestStreak = 0
        mistakes = []
        typed = ""
        wrongTries = 0
        eliminated = []
        startedAt = Date()
        finishedAt = nil
        question = nil
        phase = .asking
        advance()
    }

    private func noteMistake(_ q: Question) {
        streak = 0
        if !mistakes.contains(q.fact) { mistakes.append(q.fact) }
        deck.requeue(q.fact)
        onAnswer?(q.fact, false)
    }

    /// Hết giờ: hiện đáp án đúng rồi người học bấm "Tiếp tục".
    private func timeUp() {
        guard phase == .asking, let q = question else { return }
        if wrongTries == 0 {
            answeredCount += 1
            noteMistake(q)
        }
        phase = .wrong(picked: nil)
    }

    private func scheduleAdvance() {
        advanceTask?.cancel()
        let id = question?.id
        let delay = advanceDelay
        advanceTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.question?.id == id, self.phase == .correct else { return }
            self.advance()
        }
    }

    private func startTimer() {
        timerTask?.cancel()
        guard settings.secondsPerQuestion > 0 else {
            secondsLeft = 0
            return
        }
        secondsLeft = settings.secondsPerQuestion
        let id = question?.id
        timerTask = Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self, self.question?.id == id, self.phase == .asking else { return }
                self.secondsLeft -= 1
                if self.secondsLeft <= 0 {
                    self.timeUp()
                    return
                }
            }
        }
    }
}
