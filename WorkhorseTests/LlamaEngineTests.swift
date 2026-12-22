import Foundation
import Testing
@testable import Workhorse

@Suite("LlamaEngine & LibLlama Types Tests")
struct LlamaEngineTests {
    @Test("Shared value types store properties and conform to Equatable")
    func sharedTypes() {
        let msg = LlamaChatMessage(role: "user", content: "Hello")
        #expect(msg.role == "user")
        #expect(msg.content == "Hello")

        let stats = LlamaGenerationStats(tokensPerSecond: 20.5, timeToFirstToken: 0.4)
        #expect(stats.tokensPerSecond == 20.5)
        #expect(stats.timeToFirstToken == 0.4)

        let result = LlamaGenerationResult(
            promptTokens: 12,
            generatedTokens: 48,
            decodeSeconds: 2.0,
            timeToFirstToken: 0.3
        )
        #expect(result.promptTokens == 12)
        #expect(result.generatedTokens == 48)
        #expect(result.decodeSeconds == 2.0)
        #expect(result.timeToFirstToken == 0.3)

        let tokenEvent = LlamaGenerationEvent.token("abc")
        if case .token(let value) = tokenEvent {
            #expect(value == "abc")
        } else {
            Issue.record("Expected token event")
        }

        let finishedEvent = LlamaGenerationEvent.finished(stats)
        if case .finished(let s) = finishedEvent {
            #expect(s.tokensPerSecond == 20.5)
        } else {
            Issue.record("Expected finished event")
        }

        #expect(LlamaError.couldNotInitializeContext == LlamaError.couldNotInitializeContext)
        #expect(LlamaError.promptTooLong(promptTokens: 100, contextSize: 64) == LlamaError.promptTooLong(promptTokens: 100, contextSize: 64))
        #expect(LlamaError.generationFailed("x") == LlamaError.generationFailed("x"))
        #expect(LlamaError.cancelled == LlamaError.cancelled)
        #expect(LlamaError.cancelled != LlamaError.couldNotInitializeContext)
    }

    #if targetEnvironment(simulator)
    @Test("Simulator mock engine loads, unloads, cancels, shuts down, and streams all keyword branches")
    func simulatorMockEngineBranches() async throws {
        let engine = LlamaEngine.shared
        try await engine.load(modelURL: URL(fileURLWithPath: "/tmp/mock.gguf"), modelID: "mock")
        await engine.cancel()
        engine.shutdown()

        let cases: [(prompt: String, expectedSubstring: String)] = [
            ("この2枚の違いを教えて", "1枚目は緑がかり"),
            ("取引先へのメールを書いて", "件名：本日の御礼"),
            ("このコードを読み解いて", "async にして"),
            ("持ち物リストを作って", "両手の空くリュック"),
            ("旅の準備を教えて", "両手の空くリュック"),
            ("写真の中身を説明して", "写真は端末の外に出していません"),
            ("こんにちは", "iOS Simulator 用のモック応答です")
        ]

        for testCase in cases {
            let stream = await engine.generate(messages: [LlamaChatMessage(role: "user", content: testCase.prompt)], maxTokens: 128)
            var combined = ""
            var finishedStats: LlamaGenerationStats?
            for try await event in stream {
                switch event {
                case .token(let piece):
                    combined += piece
                case .finished(let stats):
                    finishedStats = stats
                }
            }
            #expect(combined.contains(testCase.expectedSubstring))
            #expect(finishedStats != nil)
            #expect((finishedStats?.tokensPerSecond ?? 0) > 0)
        }

        // Empty messages fallback
        let emptyStream = await engine.generate(messages: [], maxTokens: 64)
        var emptyReply = ""
        for try await event in emptyStream {
            if case .token(let piece) = event { emptyReply += piece }
        }
        #expect(emptyReply.contains("iOS Simulator 用のモック応答です"))

        // Early cancellation triggers onTermination
        let cancelStream = await engine.generate(messages: [LlamaChatMessage(role: "user", content: "この2枚の違いを教えて")], maxTokens: 64)
        for try await _ in cancelStream {
            break
        }

        await engine.unload()
    }
    #else
    @Test("Native engine handles unload, cancel, shutdown, missing context, and invalid model path")
    func nativeEngineErrorPaths() async {
        let engine = LlamaEngine.shared
        await engine.unload()
        await engine.cancel()
        engine.shutdown()

        // Generating without a loaded model throws couldNotInitializeContext
        let stream = await engine.generate(messages: [LlamaChatMessage(role: "user", content: "hi")], maxTokens: 16)
        do {
            for try await _ in stream {}
            Issue.record("Expected error when no model is loaded")
        } catch let error as LlamaError {
            #expect(error == .couldNotInitializeContext)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        // Loading a non-existent model path throws generationFailed
        let invalidURL = URL(fileURLWithPath: "/tmp/does-not-exist-\(UUID().uuidString).gguf")
        do {
            try await engine.load(modelURL: invalidURL, modelID: "invalid")
            Issue.record("Expected load to throw for missing file")
        } catch let error as LlamaError {
            #expect(error == .generationFailed("could not load model"))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        // Direct LlamaContext init with invalid path throws generationFailed
        do {
            _ = try LlamaContext(modelPath: invalidURL.path)
            Issue.record("Expected LlamaContext init to throw")
        } catch let error as LlamaError {
            #expect(error == .generationFailed("could not load model"))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
    #endif
}
