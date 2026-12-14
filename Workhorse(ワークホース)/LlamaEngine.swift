import Foundation

#if !targetEnvironment(simulator)

private nonisolated final class GenerationTaskBox: @unchecked Sendable {
    var task: Task<Void, Never>?
}

private nonisolated final class ContextBox: @unchecked Sendable {
    var context: LlamaContext?
}

actor LlamaEngine {
    static let shared = LlamaEngine()

    private nonisolated let contextBox = ContextBox()
    private nonisolated let generationTaskBox = GenerationTaskBox()
    private var loadedModelID: String?
    private var loadTask: Task<Void, Error>?

    private init() {}

    func load(modelURL: URL, modelID: String) async throws {
        if loadedModelID == modelID, contextBox.context != nil {
            return
        }
        if let loadTask {
            try await loadTask.value
            if loadedModelID == modelID, contextBox.context != nil {
                return
            }
        }

        let task = Task { [modelURL, modelID] in
            try await self.performLoad(modelURL: modelURL, modelID: modelID)
        }
        loadTask = task
        defer { loadTask = nil }
        try await task.value
    }

    private func performLoad(modelURL: URL, modelID: String) async throws {
        await unload()
        let context = try LlamaContext(modelPath: modelURL.path)
        contextBox.context = context
        self.loadedModelID = modelID
    }

    func unload() async {
        generationTaskBox.task?.cancel()
        generationTaskBox.task = nil
        contextBox.context = nil
        loadedModelID = nil
    }

    nonisolated func shutdown() {
        generationTaskBox.task?.cancel()
        generationTaskBox.task = nil
        contextBox.context = nil
    }

    func generate(
        messages: [LlamaChatMessage],
        maxTokens: Int = 512
    ) -> AsyncThrowingStream<LlamaGenerationEvent, Error> {
        let context = contextBox.context
        let taskBox = generationTaskBox
        taskBox.task?.cancel()
        taskBox.task = nil
        return AsyncThrowingStream { continuation in
            let task = Task.detached {
                do {
                    guard let context else {
                        throw LlamaError.couldNotInitializeContext
                    }
                    let result = try await context.generate(messages: messages, maxTokens: maxTokens) { piece in
                        continuation.yield(.token(piece))
                    }
                    let tokensPerSecond = result.generatedTokens > 0 && result.decodeSeconds > 0
                        ? Double(result.generatedTokens) / result.decodeSeconds
                        : 0
                    continuation.yield(.finished(LlamaGenerationStats(
                        tokensPerSecond: tokensPerSecond,
                        timeToFirstToken: result.timeToFirstToken
                    )))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            taskBox.task = task
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func cancel() {
        generationTaskBox.task?.cancel()
        generationTaskBox.task = nil
    }
}

#else

actor LlamaEngine {
    static let shared = LlamaEngine()

    private var loadedModelID: String?

    private init() {}

    func load(modelURL: URL, modelID: String) async throws {
        loadedModelID = modelID
    }

    func unload() async {
        loadedModelID = nil
    }

    nonisolated func shutdown() {}

    func generate(
        messages: [LlamaChatMessage],
        maxTokens: Int = 512
    ) -> AsyncThrowingStream<LlamaGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task.detached {
                let reply = Self.mockReply(for: messages)
                let started = Date()
                for piece in Self.chunks(of: reply, size: 6) {
                    if Task.isCancelled { break }
                    try? await Task.sleep(for: .milliseconds(30))
                    continuation.yield(.token(piece))
                }
                let elapsed = max(Date().timeIntervalSince(started), 0.001)
                continuation.yield(.finished(LlamaGenerationStats(
                    tokensPerSecond: Double(reply.count) / elapsed,
                    timeToFirstToken: 0.05
                )))
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func cancel() {}

    private static func chunks(of text: String, size: Int) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if current.count >= size {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }

    private static func mockReply(for messages: [LlamaChatMessage]) -> String {
        let prompt = messages.last(where: { $0.role == "user" })?.content ?? ""
        if prompt.contains("違い") {
            return "どちらもこの端末の中だけで見ています。1枚目は緑がかり、2枚目は青みが強いです。明るさと色味の差が目立ち、被写体の位置はほぼ同じです。"
        }
        if prompt.contains("メール") {
            return "件名：本日の御礼\n\n本日はお時間をいただきありがとうございました。次回までに要点をまとめ、こちらからご連絡します。"
        }
        if prompt.contains("コード") {
            return "この処理は、入力を順に受け取って結果を組み立てています。待ち時間がある箇所は async にして、画面の更新は処理が終わってからに分けると読みやすくなります。"
        }
        if prompt.contains("持ち物") || prompt.contains("旅") {
            return "着替え、充電器、常備薬、身分証、折りたたみ傘。移動が多い日は両手の空くリュックが向いています。"
        }
        if prompt.contains("写真") {
            return "写真は端末の外に出していません。写っているものの色と形から、内容をこの端末の中だけで説明できます。知りたい点を一言足すと、さらに絞れます。"
        }
        return "了解しました。これは iOS Simulator 用のモック応答です。実機では llama.cpp がオンデバイスで推論します。\n\(prompt)"
    }
}

#endif
