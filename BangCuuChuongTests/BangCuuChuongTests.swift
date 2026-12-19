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
        let store = ProgressStore(defaults: defaults)
        let fact = Fact(table: 3, multiplier: 4)
        for _ in 0..<5 { store.record(fact, correct: true) }
        #expect(store.level(fact) == 3)
        store.record(fact, correct: false)
        #expect(store.level(fact) == 2)
        #expect(store.stars(for: 3) == 0)
        for f in Fact.facts(of: 3) { for _ in 0..<3 { store.record(f, correct: true) } }
        #expect(store.stars(for: 3) == 3)
        #expect(ProgressStore(defaults: defaults).stars(for: 3) == 3)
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
    }
}
