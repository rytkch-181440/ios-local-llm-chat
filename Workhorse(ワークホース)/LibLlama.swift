import Foundation
#if !targetEnvironment(simulator)
import llama
#endif

struct LlamaChatMessage: Sendable {
    let role: String
    let content: String
}

struct LlamaGenerationStats: Sendable {
    let tokensPerSecond: Double
    let timeToFirstToken: Double
}

enum LlamaGenerationEvent: Sendable {
    case token(String)
    case finished(LlamaGenerationStats)
}

struct LlamaGenerationResult: Sendable {
    let promptTokens: Int
    let generatedTokens: Int
    let decodeSeconds: Double
    let timeToFirstToken: Double
}

enum LlamaError: Error, Equatable {
    case couldNotInitializeContext
    case promptTooLong(promptTokens: Int, contextSize: Int)
    case generationFailed(String)
    case cancelled
}

#if !targetEnvironment(simulator)
nonisolated final class LlamaContext: @unchecked Sendable {
    private var model: OpaquePointer
    private var context: OpaquePointer
    private var batch: OpaquePointer
    private var vocab: OpaquePointer
    private var chatTemplate: String?
    private var sampling: UnsafeMutablePointer<llama_sampler>?
    private var nCtx: Int
    private var nBatch: Int
    private var nCur: llama_pos = 0

    init(modelPath: String, contextSize: Int32 = 8192) throws {
        llama_backend_init()

        var modelParams = llama_model_default_params()
        #if targetEnvironment(simulator)
        modelParams.n_gpu_layers = 0
        #endif

        guard let model = llama_model_load_from_file(modelPath, modelParams) else {
            llama_backend_free()
            throw LlamaError.generationFailed("could not load model")
        }
        self.model = model

        let trainCtx = llama_model_n_ctx_train(model)
        let requestedCtx = contextSize > 0 ? contextSize : Int32(trainCtx > 0 ? trainCtx : 8192)
        let nCtx = trainCtx > 0 ? min(requestedCtx, trainCtx) : requestedCtx

        var contextParams = llama_context_default_params()
        contextParams.n_ctx = UInt32(nCtx)
        contextParams.n_batch = UInt32(min(nCtx, 2048))
        contextParams.n_ubatch = UInt32(min(contextParams.n_batch, 512))
        let threads = max(1, min(8, ProcessInfo.processInfo.processorCount - 2))
        contextParams.n_threads = Int32(threads)
        contextParams.n_threads_batch = Int32(threads)

        guard let context = llama_init_from_model(model, contextParams) else {
            llama_model_free(model)
            llama_backend_free()
            throw LlamaError.couldNotInitializeContext
        }
        self.context = context

        self.vocab = llama_model_get_vocab(model)
        guard let batch = llama_batch_ext_init(context) else {
            llama_free(context)
            llama_model_free(model)
            llama_backend_free()
            throw LlamaError.couldNotInitializeContext
        }
        self.batch = batch
        self.nCtx = Int(nCtx)
        self.nBatch = Int(contextParams.n_batch)

        if let template = llama_model_chat_template(model, nil) {
            chatTemplate = String(cString: template)
        }

        let samplingParams = llama_sampler_chain_default_params()
        guard let chain = llama_sampler_chain_init(samplingParams) else {
            llama_batch_ext_free(batch)
            llama_free(context)
            llama_model_free(model)
            llama_backend_free()
            throw LlamaError.couldNotInitializeContext
        }
        self.sampling = chain
        addSampler(llama_sampler_init_top_k(40))
        addSampler(llama_sampler_init_top_p(0.9, 1))
        addSampler(llama_sampler_init_temp(0.7))
        addSampler(llama_sampler_init_dist(UInt32.max))

        llama_set_abort_callback(context, { _ in
            false
        }, nil)
    }

    deinit {
        if let sampling {
            llama_sampler_free(sampling)
        }
        llama_batch_ext_free(batch)
        llama_free(context)
        llama_model_free(model)
        llama_backend_free()
    }

    func generate(
        messages: [LlamaChatMessage],
        maxTokens: Int,
        onToken: @escaping (String) -> Void
    ) async throws -> LlamaGenerationResult {
        let prompt = try makePrompt(messages: messages)
        let promptTokens = try tokenize(prompt, addSpecial: false, parseSpecial: true)
        let available = nCtx - maxTokens - 1
        guard promptTokens.count <= available else {
            throw LlamaError.promptTooLong(promptTokens: promptTokens.count, contextSize: nCtx)
        }

        try await processPrompt(promptTokens)

        var pendingUTF8: [UInt8] = []
        var generated = 0
        let decodeStart = Date()
        var firstTokenTime: TimeInterval?

        while generated < maxTokens {
            try Task.checkCancellation()
            guard let sampling else {
                throw LlamaError.generationFailed("sampler is not initialized")
            }
            let token = llama_sampler_sample(sampling, context, -1)
            guard token >= 0, !llama_vocab_is_eog(vocab, token) else { break }
            if firstTokenTime == nil {
                firstTokenTime = Date().timeIntervalSince(decodeStart)
            }

            let piece = try tokenToPiece(token)
            pendingUTF8.append(contentsOf: piece)
            if let text = String(bytes: pendingUTF8, encoding: .utf8) {
                pendingUTF8.removeAll(keepingCapacity: true)
                if !text.isEmpty {
                    onToken(text)
                }
            }

            try await processToken(token)
            generated += 1
        }

        if !pendingUTF8.isEmpty {
            onToken(String(decoding: pendingUTF8, as: UTF8.self))
        }

        let decodeSeconds = Date().timeIntervalSince(decodeStart)
        return LlamaGenerationResult(
            promptTokens: promptTokens.count,
            generatedTokens: generated,
            decodeSeconds: decodeSeconds,
            timeToFirstToken: firstTokenTime ?? decodeSeconds
        )
    }

    func clearMemory() {
        llama_memory_clear(llama_get_memory(context), true)
        nCur = 0
    }

    private func addSampler(_ sampler: UnsafeMutablePointer<llama_sampler>?) {
        guard let sampling, let sampler else { return }
        llama_sampler_chain_add(sampling, sampler)
    }

    private func makePrompt(messages: [LlamaChatMessage]) throws -> String {
        if let prompt = try applyChatTemplate(messages: messages) {
            return prompt
        }
        return fallbackPrompt(messages: messages)
    }

    private func applyChatTemplate(messages: [LlamaChatMessage]) throws -> String? {
        try withChatMessages(messages) { chat, count -> String? in
            let requiredSize = withTemplatePointer { template in
                llama_chat_apply_template(template, chat, count, true, nil, 0)
            }
            guard requiredSize >= 0 else { return nil }
            let required = Int(requiredSize)

            let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: required + 1)
            defer { buffer.deallocate() }
            let written = withTemplatePointer { template in
                llama_chat_apply_template(template, chat, count, true, buffer, Int32(required))
            }
            guard written >= 0 else { return nil }
            buffer[required] = 0
            return String(cString: buffer)
        }
    }

    private func withTemplatePointer<T>(_ body: (UnsafePointer<CChar>?) -> T) -> T {
        if let chatTemplate {
            return chatTemplate.withCString { body($0) }
        }
        return body(nil)
    }

    private func fallbackPrompt(messages: [LlamaChatMessage]) -> String {
        var prompt = ""
        for message in messages {
            let role = message.role == "user" ? "User" : "Assistant"
            prompt += "\(role): \(message.content)\n"
        }
        prompt += "Assistant:"
        return prompt
    }

    private func withChatMessages<R>(
        _ messages: [LlamaChatMessage],
        _ body: (UnsafePointer<llama_chat_message>, Int) throws -> R
    ) throws -> R {
        let count = messages.count
        let chat = UnsafeMutablePointer<llama_chat_message>.allocate(capacity: messages.count)
        var allocated: [UnsafeMutablePointer<CChar>] = []
        defer {
            for pointer in allocated {
                free(pointer)
            }
            chat.deallocate()
        }

        for (index, message) in messages.enumerated() {
            guard let role = strdup(message.role), let content = strdup(message.content) else {
                throw LlamaError.generationFailed("could not build chat prompt")
            }
            allocated.append(role)
            allocated.append(content)
            chat[index].role = UnsafePointer(role)
            chat[index].content = UnsafePointer(content)
        }
        return try body(UnsafePointer(chat), count)
    }

    private func tokenize(_ text: String, addSpecial: Bool, parseSpecial: Bool) throws -> [llama_token] {
        var tokens = [llama_token](repeating: 0, count: text.utf8.count + 16)
        let count = text.withCString { pointer in
            llama_tokenize(vocab, pointer, Int32(text.utf8.count), &tokens, Int32(tokens.count), addSpecial, parseSpecial)
        }
        if count < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-count))
            let finalCount = text.withCString { pointer in
                llama_tokenize(vocab, pointer, Int32(text.utf8.count), &tokens, Int32(tokens.count), addSpecial, parseSpecial)
            }
            guard finalCount >= 0 else {
                throw LlamaError.generationFailed("tokenization failed")
            }
            return Array(tokens.prefix(Int(finalCount)))
        }
        return Array(tokens.prefix(Int(count)))
    }

    private func tokenToPiece(_ token: llama_token) throws -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 128)
        while true {
            let count = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
            if count < 0 {
                buffer = [CChar](repeating: 0, count: Int(-count))
                continue
            }
            guard count > 0 else { return [] }
            return buffer.prefix(Int(count)).map { UInt8(bitPattern: $0) }
        }
    }

    private func processPrompt(_ tokens: [llama_token]) async throws {
        clearMemory()
        nCur = 0
        var position: llama_pos = 0
        var offset = 0

        while offset < tokens.count {
            let end = min(offset + nBatch, tokens.count)
            let chunk = Array(tokens[offset..<end])
            llama_batch_ext_clear(batch)

            for (chunkOffset, token) in chunk.enumerated() {
                let index = llama_batch_ext_add_token(batch, 0, token)
                guard index >= 0 else {
                    throw LlamaError.generationFailed("could not add token to batch")
                }
                var pos = position + llama_pos(chunkOffset)
                llama_batch_ext_set_pos(batch, index, &pos)
                let wantsLogits = end == tokens.count && chunkOffset == chunk.count - 1
                llama_batch_ext_set_output_logits(batch, index, wantsLogits)
            }

            if llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) != 0 {
                throw LlamaError.generationFailed("prompt processing failed")
            }
            position += llama_pos(chunk.count)
            offset = end
        }
        nCur = position
    }

    private func processToken(_ token: llama_token) async throws {
        llama_batch_ext_clear(batch)
        let index = llama_batch_ext_add_token(batch, 0, token)
        guard index >= 0 else {
            throw LlamaError.generationFailed("could not add token to batch")
        }
        var pos = nCur
        llama_batch_ext_set_pos(batch, index, &pos)
        llama_batch_ext_set_output_logits(batch, index, true)
        if llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) != 0 {
            throw LlamaError.generationFailed("token processing failed")
        }
        nCur += 1
    }
}
#endif
