import Foundation

@main
enum LocalTranslationTests {
    static func main() async throws {
        let source = "We're also better able to make agile and adaptive decisions, even in complex environments."
        let good = Translation.Explanation(phrase: "even in", explanation: "即使在")
        let bad = Translation.Explanation(phrase: "better able to", explanation: "better able to...")
        let fixed = try await LocalTranslation.checkedPhrases([bad, good], source: source, meaning: "即使在复杂环境中，我们也更能灵活决策。")
        print(fixed.map { $0.explanation })
        precondition(fixed.count == 2 && fixed[1].explanation == good.explanation && fixed[0].phrase == bad.phrase)
        for text in [source, "beautiful", "She looked up the word in a dictionary.", "Learning a language takes time. Practice makes progress."] {
            let start = Date()
            var first: String?
            let result = try await LocalTranslation.translate(text) { partial in
                first = partial.meaning
                print("preview", Date().timeIntervalSince(start))
            }
            print("full", Date().timeIntervalSince(start), first == result.meaning)
            for item in result.phrases ?? [] {
                precondition(item.explanation.range(of: "\\p{script=Han}", options: .regularExpression) != nil)
            }
            precondition(first == result.meaning)
            let repeatStart = Date()
            let cached = try await LocalTranslation.translate(text)
            precondition(cached.meaning == result.meaning)
            print("cache", Date().timeIntervalSince(repeatStart))
            print(text, result.meaning, result.phonetic ?? "", result.phrases?.map { $0.phrase + " " + $0.explanation } ?? [])
            precondition(text.contains(" ") ? result.phrases?.isEmpty == false : result.phonetic?.isEmpty == false)
        }
    }
}
