import Foundation
import NaturalLanguage

enum Pinyin {
    // 长词优先，没收录的部分交给系统。
    static let words: [String: String] = {
        guard let url = Bundle.main.url(forResource: "pinyin", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return entries
    }()

    private static let maxLength = words.keys.map(\.count).max() ?? 0

    // 只有整段选区恰好是一个词时，拼音才跟在后面。
    static func isSingleWord(_ text: String) -> Bool {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.simplifiedChinese)
        tokenizer.string = text
        let range = text.startIndex..<text.endIndex
        return tokenizer.tokens(for: range) == [range]
    }

    static func convert(_ text: String) -> String {
        // 只转换连续的汉字，保留数字、标点和换行。
        return text.replacing(try! Regex(#"\p{script=Han}+"#)) { match in
            let run = text[match.range]
            var parts: [String] = []
            var start = run.startIndex
            var index = start
            func appendSystemReading() {
                guard start < index else { return }
                let chunk = String(run[start..<index])
                parts.append(chunk.applyingTransform(.toLatin, reverse: false) ?? chunk)
            }
            while index < run.endIndex {
                // 最多检查一个长词，避免每个字都遍历整本词典。
                var candidate = run[index...].prefix(maxLength)
                while !candidate.isEmpty && words[String(candidate)] == nil {
                    candidate = candidate.dropLast()
                }
                if let reading = words[String(candidate)] {
                    appendSystemReading()
                    parts.append(reading)
                    index = candidate.endIndex
                    start = index
                } else {
                    index = run.index(after: index)
                }
            }
            appendSystemReading()
            // 只在汉字和数字相接处补空格。
            let before = text[..<run.startIndex].last?.isNumber == true ? " " : ""
            let after = text[run.endIndex...].first?.isNumber == true ? " " : ""
            return before + parts.joined(separator: " ") + after
        }
    }
}
