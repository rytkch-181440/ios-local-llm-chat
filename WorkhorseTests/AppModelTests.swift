import Foundation
import Testing
@testable import Workhorse

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func makeStubSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [StubURLProtocol.self]
    return URLSession(configuration: config)
}

@Suite("AppModel Tests", .serialized)
@MainActor
struct AppModelTests {
    @Test("Supporting enums and structs behave as expected")
    func supportingTypes() {
        #expect(EngineState.idle == .idle)
        #expect(EngineState.loading != .ready)
        #expect(EngineState.failed != .idle)

        #expect(ModelFilter.allCases.count == 4)
        for filter in ModelFilter.allCases {
            #expect(filter.id == filter.rawValue)
        }

        #expect(AttachmentSource.allCases.count == 3)
        #expect(AttachmentSource.camera.symbol == "camera")
        #expect(AttachmentSource.photos.symbol == "photo")
        #expect(AttachmentSource.files.symbol == "doc")
        for source in AttachmentSource.allCases {
            #expect(source.id == source.rawValue)
        }

        let recipe = Recipe(name: "スープ", minutes: "10分")
        #expect(recipe.id == "スープ")

        let visionModel = LocalModel(
            id: "v",
            name: "Vision",
            vendor: "Vendor",
            sizeGB: 1.5,
            supportsImage: true,
            fileName: "v.gguf",
            downloadURL: nil,
            isCustom: false,
            state: .active
        )
        #expect(visionModel.lightweight)
        #expect(visionModel.detail == "Vendor・画像対応・1.5 GB")
        #expect(visionModel.isOnDevice)
        #expect(visionModel.isActive)
        #expect(visionModel.downloadProgress == nil)

        var textModel = LocalModel(
            id: "t",
            name: "Text",
            vendor: "Vendor",
            sizeGB: 2.5,
            supportsImage: false,
            fileName: "t.gguf",
            downloadURL: nil,
            isCustom: false,
            state: .saved
        )
        #expect(!textModel.lightweight)
        #expect(textModel.detail == "Vendor・テキスト・2.5 GB")
        #expect(textModel.isOnDevice)
        #expect(!textModel.isActive)

        textModel.state = .available
        #expect(!textModel.isOnDevice)
        #expect(!textModel.isActive)
        #expect(textModel.downloadProgress == nil)

        textModel.state = .downloading(0.45)
        #expect(!textModel.isOnDevice)
        #expect(!textModel.isActive)
        #expect(textModel.downloadProgress == 0.45)
    }

    @Test("Initial state, storage metrics, filters, sections, and placeholders")
    func initialStateAndComputedProperties() {
        let model = AppModel(urlSession: makeStubSession())

        #expect(model.threads.count == 7)
        #expect(model.photos.count == 8)
        #expect(model.activeThread == nil)
        #expect(model.activeModel == nil)
        #expect(model.composerPlaceholder == "Workhorseにメッセージ")
        #expect(!model.canSend)

        // Sections
        #expect(model.sections.map(\.title) == ["今日", "昨日", "過去7日間"])
        model.threads.removeAll { $0.section == "昨日" }
        #expect(model.sections.map(\.title) == ["今日", "過去7日間"])

        // Storage metrics & zero capacity edge case
        model.models = [
            LocalModel(id: "a", name: "A", vendor: "V", sizeGB: 1.0, supportsImage: true, fileName: "a.gguf", downloadURL: nil, isCustom: false, state: .active),
            LocalModel(id: "b", name: "B", vendor: "V", sizeGB: 3.0, supportsImage: false, fileName: "b.gguf", downloadURL: nil, isCustom: false, state: .saved),
            LocalModel(id: "c", name: "C", vendor: "V", sizeGB: 1.5, supportsImage: false, fileName: "c.gguf", downloadURL: nil, isCustom: false, state: .available)
        ]
        #expect(model.activeModel?.id == "a")
        #expect(model.usedGB == 4.0)
        #expect(abs(model.freeGB - 46.1) < 0.01)
        #expect(model.usedFraction > 0 && model.usedFraction < 1)

        model.totalCapacityGB = 0
        #expect(model.usedFraction == 0)
        #expect(model.freeGB == 0)

        // Filters
        model.filter = .all
        #expect(model.installedModels.count == 2)
        #expect(model.availableModels.count == 1)

        model.filter = .saved
        #expect(model.installedModels.count == 2)
        #expect(model.availableModels.isEmpty)

        model.filter = .vision
        #expect(model.installedModels.map(\.id) == ["a"])
        #expect(model.availableModels.isEmpty)

        model.filter = .light
        #expect(model.installedModels.map(\.id) == ["a"])
        #expect(model.availableModels.map(\.id) == ["c"])

        // canSend with whitespace, text, and photos
        model.draft = "   \n  "
        #expect(!model.canSend)
        model.draft = "hello"
        #expect(model.canSend)
        model.draft = ""
        model.selectedPhotoIDs = [0]
        #expect(model.canSend)
    }

    @Test("Navigation, sidebar, model library, monitor, and attachment state transitions")
    func uiStateTransitions() {
        let model = AppModel(urlSession: makeStubSession())

        model.toggleSidebar()
        #expect(model.sidebarOpen)
        model.closeSidebar()
        #expect(!model.sidebarOpen)

        model.sidebarOpen = true
        model.openModelLibrary()
        #expect(model.modelLibraryOpen)
        #expect(!model.sidebarOpen)
        model.closeModelLibrary()
        #expect(!model.modelLibraryOpen)

        // Monitor requires active thread
        model.openMonitor()
        #expect(!model.monitorOpen)

        // Attachments demo prompt & untouched dismiss
        model.toggleAttachments()
        #expect(model.attachmentsOpen)
        #expect(model.draft == AppModel.demoPrompt)
        #expect(model.selectedPhotoIDs == [0, 1])
        #expect(model.attachmentSource == .photos)

        model.toggleAttachments()
        #expect(!model.attachmentsOpen)
        #expect(model.draft.isEmpty)
        #expect(model.selectedPhotoIDs.isEmpty)

        // Attachments touched dismiss preserves user edits
        model.toggleAttachments()
        model.draft = "編集済み"
        model.dismissAttachments()
        #expect(!model.attachmentsOpen)
        #expect(model.draft == "編集済み")

        // togglePhoto max 4 and toggle off
        model.selectedPhotoIDs = []
        for id in 0..<6 {
            model.togglePhoto(id)
        }
        #expect(model.selectedPhotoIDs == [0, 1, 2, 3])
        model.togglePhoto(1)
        #expect(model.selectedPhotoIDs == [0, 2, 3])

        // Select thread, open monitor, start new chat
        model.selectThread("fridge")
        #expect(model.activeThreadID == "fridge")
        #expect(model.composerPlaceholder == "続けて質問する")
        model.attachmentsOpen = true
        model.openMonitor()
        #expect(model.monitorOpen)
        #expect(!model.attachmentsOpen)
        model.closeMonitor()
        #expect(!model.monitorOpen)

        model.startNewChat()
        #expect(model.activeThreadID == nil)
        #expect(model.draft.isEmpty)
        #expect(model.selectedPhotoIDs.isEmpty)
        #expect(!model.attachmentsOpen)
        #expect(!model.sidebarOpen)
        #expect(!model.monitorOpen)
    }

    @Test("send, stopGenerating, and regenerate handle guidance states and edge cases")
    func chatGuidanceAndControlPaths() {
        let model = AppModel(urlSession: makeStubSession())

        // send() with empty input is a no-op
        let initialCount = model.threads.count
        model.send()
        #expect(model.threads.count == initialCount)

        // Photo-only send creates new thread with default photo prompt and idle guidance
        model.selectedPhotoIDs = [0]
        model.send()
        #expect(model.threads.count == initialCount + 1)
        #expect(model.activeThread?.messages.first?.text == "この写真について教えて")
        #expect(model.activeThread?.messages.last?.text.contains("モデルがありません") == true)
        #expect(model.activeThread?.isGenerating == false)

        // Loading guidance
        model.engineState = .loading
        model.draft = "テスト"
        model.send()
        #expect(model.activeThread?.messages.last?.text.contains("モデルを読み込んでいます") == true)

        // Failed guidance without custom error
        model.engineState = .failed
        model.engineError = nil
        model.draft = "失敗テスト1"
        model.send()
        #expect(model.activeThread?.messages.last?.text.contains("モデルライブラリで状態を確認してください") == true)

        // Failed guidance with custom error
        model.engineError = "ファイル破損"
        model.draft = "失敗テスト2"
        model.send()
        #expect(model.activeThread?.messages.last?.text.contains("ファイル破損") == true)

        // regenerate() with engine not ready produces guidance
        model.regenerate()
        #expect(model.activeThread?.messages.last?.text.contains("ファイル破損") == true)

        // stopGenerating() with empty streaming message
        let idx = model.threads.firstIndex { $0.id == model.activeThreadID }!
        model.threads[idx].messages.append(ChatMessage(role: .assistant, text: "", isStreaming: true))
        model.threads[idx].isGenerating = true
        model.stopGenerating()
        #expect(model.threads[idx].isGenerating == false)
        #expect(model.threads[idx].messages.last?.text.contains("生成を停止しました") == true)

        // stopGenerating() with partial streaming text preserves text
        model.threads[idx].messages.append(ChatMessage(role: .assistant, text: "途中まで", isStreaming: true))
        model.threads[idx].isGenerating = true
        model.stopGenerating()
        #expect(model.threads[idx].messages.last?.text == "途中まで")

        // send() finishes an already-streaming empty message before appending
        model.threads[idx].messages.append(ChatMessage(role: .assistant, text: "", isStreaming: true))
        model.threads[idx].isGenerating = true
        model.draft = "次の質問"
        model.send()
        #expect(model.threads[idx].messages.contains { $0.text == "生成を停止しました。" })

        // regenerate() no-op when last message is user
        model.threads[idx].messages.append(ChatMessage(role: .user, text: "最後がユーザー"))
        let countBefore = model.threads[idx].messages.count
        model.regenerate()
        #expect(model.threads[idx].messages.count == countBefore)

        // stopGenerating() & regenerate() no-op when activeThreadID is nil
        model.activeThreadID = nil
        model.stopGenerating()
        model.regenerate()
    }

    @Test("refreshCustomModels detects and removes custom .gguf files")
    func customModelScanning() throws {
        ModelCatalog.ensureModelsDirectory()
        let fileName = "custom-unit-test-\(UUID().uuidString).gguf"
        let fileURL = ModelCatalog.fileURL(for: fileName)
        try Data(repeating: 0x01, count: 2048).write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let model = AppModel(urlSession: makeStubSession())
        let customID = "custom-\(fileName)"
        #expect(model.models.contains { $0.id == customID && $0.isCustom && $0.state == .saved })

        // Calling again keeps existing entry in .saved
        model.refreshCustomModels()
        #expect(model.models.filter { $0.id == customID }.count == 1)

        // Removing the file cleans it up on refresh
        try FileManager.default.removeItem(at: fileURL)
        model.refreshCustomModels()
        #expect(!model.models.contains { $0.id == customID })
    }

    @Test("deleteModel removes files, resets catalog state, removes custom models, and unloads active model")
    func deleteModelLifecycle() async throws {
        ModelCatalog.ensureModelsDirectory()
        let savedFile = "delete-saved-\(UUID().uuidString).gguf"
        let activeFile = "delete-active-\(UUID().uuidString).gguf"
        let customFile = "delete-custom-\(UUID().uuidString).gguf"
        let savedURL = ModelCatalog.fileURL(for: savedFile)
        let activeURL = ModelCatalog.fileURL(for: activeFile)
        let customURL = ModelCatalog.fileURL(for: customFile)

        try Data(repeating: 0x11, count: 128).write(to: savedURL)
        try Data(repeating: 0x22, count: 128).write(to: activeURL)
        try Data(repeating: 0x33, count: 128).write(to: customURL)
        defer {
            try? FileManager.default.removeItem(at: savedURL)
            try? FileManager.default.removeItem(at: activeURL)
            try? FileManager.default.removeItem(at: customURL)
        }

        let model = AppModel(urlSession: makeStubSession())
        model.models = [
            LocalModel(id: "cat-saved", name: "CatSaved", vendor: "V", sizeGB: 1.0, supportsImage: false, fileName: savedFile, downloadURL: URL(string: "https://example.com/a.gguf"), isCustom: false, state: .saved),
            LocalModel(id: "cat-active", name: "CatActive", vendor: "V", sizeGB: 1.0, supportsImage: false, fileName: activeFile, downloadURL: URL(string: "https://example.com/b.gguf"), isCustom: false, state: .active),
            LocalModel(id: "custom-1", name: "Custom", vendor: "Custom", sizeGB: 0.5, supportsImage: false, fileName: customFile, downloadURL: nil, isCustom: true, state: .saved),
            LocalModel(id: "cat-avail", name: "CatAvail", vendor: "V", sizeGB: 1.0, supportsImage: false, fileName: savedFile, downloadURL: URL(string: "https://example.com/c.gguf"), isCustom: false, state: .available)
        ]
        model.engineState = .ready
        model.engineReadyModelID = "cat-active"
        model.activeThreadID = "fridge"

        // Non-existent or non-installed models are no-ops
        model.deleteModel("unknown")
        model.deleteModel("cat-avail")
        #expect(FileManager.default.fileExists(atPath: savedURL.path))

        // Delete saved catalog model -> file deleted, state becomes .available
        model.deleteModel("cat-saved")
        #expect(!FileManager.default.fileExists(atPath: savedURL.path))
        #expect(model.models.first { $0.id == "cat-saved" }?.state == .available)
        #expect(model.engineState == .ready)

        // Delete active catalog model -> file deleted, engine reset to .idle, streaming finished
        model.deleteModel("cat-active")
        #expect(!FileManager.default.fileExists(atPath: activeURL.path))
        #expect(model.models.first { $0.id == "cat-active" }?.state == .available)
        #expect(model.engineState == .idle)
        #expect(model.engineReadyModelID == nil)
        #expect(model.activeThread?.isGenerating == false)

        // Delete custom model -> file deleted, entry removed from models
        model.deleteModel("custom-1")
        #expect(!FileManager.default.fileExists(atPath: customURL.path))
        #expect(!model.models.contains { $0.id == "custom-1" })
    }

    @Test("obtainModel downloads, handles errors, and cancels cleanly with stubbed URLSession")
    func downloadLifecycle() async throws {
        let testFileName = "stub-download-\(UUID().uuidString).gguf"
        let destination = ModelCatalog.fileURL(for: testFileName)
        defer { try? FileManager.default.removeItem(at: destination) }

        let session = makeStubSession()
        let model = AppModel(urlSession: session)
        let testURL = URL(string: "https://example.com/\(testFileName)")!
        model.models = [
            LocalModel(id: "dl-1", name: "DL1", vendor: "Test", sizeGB: 0.1, supportsImage: false, fileName: testFileName, downloadURL: testURL, isCustom: false, state: .available),
            LocalModel(id: "saved-1", name: "S1", vendor: "Test", sizeGB: 0.1, supportsImage: false, fileName: testFileName, downloadURL: testURL, isCustom: false, state: .saved)
        ]

        // Unknown id & already saved id are no-ops
        model.obtainModel("missing")
        model.obtainModel("saved-1")
        #expect(model.models[1].state == .saved)

        // 1. Success download
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Length": "16"])!
            return (response, Data(repeating: 0x55, count: 16))
        }
        model.obtainModel("dl-1")
        try await waitUntil { model.models[0].state == .saved }
        #expect(FileManager.default.fileExists(atPath: destination.path))

        // 2. Overwrite existing file on re-download
        model.models[0].state = .available
        model.obtainModel("dl-1")
        try await waitUntil { model.models[0].state == .saved }

        // 3. HTTP 500 failure
        model.models[0].state = .available
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        model.obtainModel("dl-1")
        try await waitUntil { model.models[0].state == .available && model.engineError == "モデルのダウンロードに失敗しました。" }

        // 4. Network error
        model.engineError = nil
        StubURLProtocol.handler = { _ in
            throw URLError(.notConnectedToInternet)
        }
        model.obtainModel("dl-1")
        try await waitUntil { model.models[0].state == .available && model.engineError != nil }

        // 5. Cancel while downloading via obtainModel & startNewChat
        StubURLProtocol.handler = { _ in
            throw URLError(.cancelled)
        }
        model.obtainModel("dl-1")
        model.obtainModel("dl-1")
        #expect(model.models[0].state == .available)

        model.obtainModel("dl-1")
        model.startNewChat()
        #expect(model.models[0].state == .available)
        session.invalidateAndCancel()
    }

    @Test("activateModel and live generation flow")
    func activateAndGenerateFlow() async throws {
        let model = AppModel(urlSession: makeStubSession())
        let fakeFile1 = "fake-active-1-\(UUID().uuidString).gguf"
        let fakeFile2 = "fake-active-2-\(UUID().uuidString).gguf"
        model.models = [
            LocalModel(id: "m1", name: "M1", vendor: "V", sizeGB: 1.0, supportsImage: false, fileName: fakeFile1, downloadURL: nil, isCustom: true, state: .saved),
            LocalModel(id: "m2", name: "M2", vendor: "V", sizeGB: 1.2, supportsImage: false, fileName: fakeFile2, downloadURL: nil, isCustom: true, state: .saved),
            LocalModel(id: "m3", name: "M3", vendor: "V", sizeGB: 1.0, supportsImage: false, fileName: fakeFile1, downloadURL: nil, isCustom: false, state: .available)
        ]

        // Invalid or not-on-device models are no-ops
        model.activateModel("missing")
        model.activateModel("m3")
        #expect(model.engineState == .idle)

        #if targetEnvironment(simulator)
        // Activate m1 -> succeeds on Simulator mock engine
        model.activateModel("m1")
        try await waitUntil { model.engineState == .ready && model.engineReadyModelID == "m1" }
        #expect(model.models[0].state == .active)

        // Activating same active ready model is a no-op
        model.activateModel("m1")
        #expect(model.engineState == .ready)

        // Send message and wait for streaming completion
        model.draft = "メールを書いて"
        model.send()
        try await waitUntil { model.activeThread?.isGenerating == false }
        #expect(model.activeThread?.messages.last?.text.contains("件名") == true)
        #expect((model.activeThread?.tokensPerSecond ?? 0) > 0)

        // Regenerate while ready
        model.regenerate()
        try await waitUntil { model.activeThread?.isGenerating == false }
        #expect(model.activeThread?.messages.last?.showsActions == true)

        // Switch active model from m1 to m2
        model.activateModel("m2")
        try await waitUntil { model.engineState == .ready && model.engineReadyModelID == "m2" }
        #expect(model.models[0].state == .saved)
        #expect(model.models[1].state == .active)
        #else
        // On native macOS/iOS without a real GGUF file, activateModel transitions to .failed
        model.activateModel("m1")
        try await waitUntil { model.engineState == .failed }
        #expect(model.models[0].state == .saved)
        #expect(model.engineReadyModelID == nil)
        #expect(model.engineError != nil)
        #endif
    }

    private func waitUntil(timeoutSeconds: Double = 3.0, condition: @escaping @MainActor () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while !condition() {
            if Date() > deadline {
                Issue.record("Timed out waiting for condition")
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
