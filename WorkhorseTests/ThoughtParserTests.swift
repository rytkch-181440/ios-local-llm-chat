import Testing
@testable import Workhorse

@Suite("ThoughtParser Tests")
struct ThoughtParserTests {
    @Test("Plain text without thinking tags returns answer only")
    func plainText() {
        let parsed = ThoughtParser.parse("こんにちは、お手伝いします。", isStreaming: false)
        #expect(parsed.thought == nil)
        #expect(parsed.answer == "こんにちは、お手伝いします。")
        #expect(!parsed.isThinking)
        #expect(!parsed.hasThought)
    }

    @Test("Completed think block separates thought and answer cleanly")
    func completedThinkBlock() {
        let raw = "<think>\nまずユーザーの意図を確認する。\n次に簡潔に答える。\n</think>\n\nこれが最終的な回答です。"
        let parsed = ThoughtParser.parse(raw, isStreaming: false)
        #expect(parsed.thought == "まずユーザーの意図を確認する。\n次に簡潔に答える。")
        #expect(parsed.answer == "これが最終的な回答です。")
        #expect(!parsed.isThinking)
        #expect(parsed.hasThought)
    }

    @Test("Unclosed think block during streaming reports isThinking = true")
    func streamingUnclosedThink() {
        let raw = "<think>\n条件を整理しています..."
        let streaming = ThoughtParser.parse(raw, isStreaming: true)
        #expect(streaming.thought == "条件を整理しています...")
        #expect(streaming.answer.isEmpty)
        #expect(streaming.isThinking)
        #expect(streaming.hasThought)

        let stopped = ThoughtParser.parse(raw, isStreaming: false)
        #expect(stopped.thought == "条件を整理しています...")
        #expect(stopped.answer.isEmpty)
        #expect(!stopped.isThinking)
        #expect(stopped.hasThought)
    }

    @Test("Supports alternative thought tags and multiple blocks")
    func alternativeTagsAndMultipleBlocks() {
        let raw = "<thought>1つ目の思考</thought>前半の回答<|thought|>2つ目の思考<|/thought|>後半の回答"
        let parsed = ThoughtParser.parse(raw, isStreaming: false)
        #expect(parsed.thought == "1つ目の思考\n\n2つ目の思考")
        #expect(parsed.answer == "前半の回答後半の回答")
        #expect(!parsed.isThinking)
    }

    @Test("Just opened empty think tag still reports hasThought while streaming")
    func emptyOpenedThinkTag() {
        let parsed = ThoughtParser.parse("<think>", isStreaming: true)
        #expect(parsed.thought == "")
        #expect(parsed.answer.isEmpty)
        #expect(parsed.isThinking)
        #expect(parsed.hasThought)
    }
}
