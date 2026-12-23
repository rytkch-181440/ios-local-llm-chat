import Foundation

struct ParsedAssistantContent: Equatable {
    let thought: String?
    let answer: String
    let isThinking: Bool

    var hasThought: Bool {
        if let thought, !thought.isEmpty { return true }
        return isThinking
    }
}

enum ThoughtParser {
    private static let tagPairs: [(open: String, close: String)] = [
        ("<think>", "</think>"),
        ("<thought>", "</thought>"),
        ("<|thought|>", "<|/thought|>")
    ]

    static func parse(_ rawText: String, isStreaming: Bool = false) -> ParsedAssistantContent {
        var thoughts: [String] = []
        var answerParts: [String] = []
        var cursor = rawText.startIndex
        var unclosedThought = false

        while cursor < rawText.endIndex {
            guard let nextOpen = findNextOpenTag(in: rawText, from: cursor) else {
                answerParts.append(String(rawText[cursor...]))
                break
            }

            if nextOpen.range.lowerBound > cursor {
                answerParts.append(String(rawText[cursor..<nextOpen.range.lowerBound]))
            }

            let thoughtStart = nextOpen.range.upperBound
            if let closeRange = rawText.range(of: nextOpen.closeTag, range: thoughtStart..<rawText.endIndex) {
                let piece = String(rawText[thoughtStart..<closeRange.lowerBound])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty {
                    thoughts.append(piece)
                }
                cursor = closeRange.upperBound
            } else {
                let piece = String(rawText[thoughtStart...])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                thoughts.append(piece)
                unclosedThought = true
                cursor = rawText.endIndex
            }
        }

        let combinedThought: String? = thoughts.isEmpty
            ? nil
            : thoughts.joined(separator: "\n\n")
        let combinedAnswer = answerParts
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return ParsedAssistantContent(
            thought: combinedThought,
            answer: combinedAnswer,
            isThinking: isStreaming && unclosedThought
        )
    }

    private static func findNextOpenTag(
        in text: String,
        from start: String.Index
    ) -> (range: Range<String.Index>, closeTag: String)? {
        var earliest: (range: Range<String.Index>, closeTag: String)?
        for pair in tagPairs {
            if let range = text.range(of: pair.open, range: start..<text.endIndex) {
                if earliest == nil || range.lowerBound < earliest!.range.lowerBound {
                    earliest = (range, pair.close)
                }
            }
        }
        return earliest
    }
}
