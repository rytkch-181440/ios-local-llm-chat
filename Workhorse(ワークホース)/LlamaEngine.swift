import Foundation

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
