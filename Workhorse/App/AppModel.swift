import Foundation
import SwiftUI

enum EngineState: Equatable {
    case idle
    case loading
    case ready
    case failed
}

enum ModelFilter: String, CaseIterable, Identifiable {
    case all = "すべて"
    case saved = "保存済み"
    case vision = "画像対応"
    case light = "軽量"
    var id: String { rawValue }
}

enum InstallState: Equatable {
    case active
    case saved
    case available
    case downloading(Double)
}

struct LocalModel: Identifiable, Equatable {
    let id: String
    let name: String
    let vendor: String
    let sizeGB: Double
    let supportsImage: Bool
    let fileName: String?
    let downloadURL: URL?
    let isCustom: Bool
    var state: InstallState

    var lightweight: Bool { sizeGB <= 2.0 }

    var detail: String {
        let kind = supportsImage ? "画像対応" : "テキスト"
        return "\(vendor)・\(kind)・\(String(format: "%.1f", sizeGB)) GB"
    }

    var isOnDevice: Bool {
        switch state {
        case .active, .saved: true
        default: false
        }
    }

    var isActive: Bool {
        if case .active = state { return true }
        return false
    }

    var downloadProgress: Double? {
        if case .downloading(let value) = state { return value }
        return nil
    }
}

enum AttachmentSource: String, CaseIterable, Identifiable {
    case camera = "カメラ"
    case photos = "写真"
    case files = "ファイル"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .camera: "camera"
        case .photos: "photo"
        case .files: "doc"
        }
    }
}

struct LibraryPhoto: Identifiable {
    let id: Int
    let color: Color
}

struct Recipe: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let minutes: String
}

struct ChatMessage: Identifiable {
    enum Role { case user, assistant }
    let id = UUID()
    var role: Role
    var text: String
    var filename: String?
    var photoIDs: [Int] = []
    var recipes: [Recipe] = []
    var showsActions = false
    var isStreaming = false
}

struct ChatThread: Identifiable {
    let id: String
    var title: String
    var section: String
    var messages: [ChatMessage]
    var tokensPerSecond: Double
    var memoryGB: Double
    var cpuPercent: Int
    var timeToFirstToken: Double
    var isGenerating: Bool
}

@Observable
final class AppModel {
    var threads: [ChatThread]
    var models: [LocalModel]
    var activeThreadID: String?
    var draft = ""
    var sidebarOpen = false
    var modelLibraryOpen = false
    var attachmentsOpen = false
    var monitorOpen = false
    var offlineOnly = true
    var filter: ModelFilter = .all
    var attachmentSource: AttachmentSource = .photos
    var selectedPhotoIDs: [Int] = []
    var totalCapacityGB = 50.1
    var engineState: EngineState = .idle
    var engineReadyModelID: String?
    var engineError: String?

    let photos: [LibraryPhoto] = [
        LibraryPhoto(id: 0, color: Theme.mint),
        LibraryPhoto(id: 1, color: Theme.lavender),
        LibraryPhoto(id: 2, color: Theme.cream),
        LibraryPhoto(id: 3, color: Theme.tileGray),
        LibraryPhoto(id: 4, color: Theme.blushTile),
        LibraryPhoto(id: 5, color: Theme.tileGray),
        LibraryPhoto(id: 6, color: Theme.mint),
        LibraryPhoto(id: 7, color: Theme.cream)
    ]

    static let demoPrompt = "この2枚の違いを教えて"
    private let urlSession: URLSession
    private var downloadTasks: [String: URLSessionDownloadTask] = [:]
    private var downloadObservations: [String: NSKeyValueObservation] = [:]

    init(urlSession: URLSession = .shared) {
        self.urlSession = urlSession
        models = Self.makeModels()
        threads = [
            ChatThread(
                id: "fridge",
                title: "冷蔵庫の材料で夕食",
                section: "今日",
                messages: [
                    ChatMessage(
                        role: .user,
                        text: "この材料で今夜作れるものは？30分以内がいい",
                        filename: "fridge.jpg"
                    ),
                    ChatMessage(
                        role: .assistant,
                        text: "卵、ほうれん草、ベーコン、玉ねぎが見えます。\n30分以内なら、この3品がおすすめです。",
                        recipes: [
                            Recipe(name: "ほうれん草のオムレツ", minutes: "15分"),
                            Recipe(name: "玉ねぎと卵のスープ", minutes: "10分"),
                            Recipe(name: "ベーコンのバター醤油炒め", minutes: "10分")
                        ],
                        showsActions: true
                    ),
                    ChatMessage(
                        role: .user,
                        text: "1つ目の作り方を教えて"
                    ),
                    ChatMessage(
                        role: .assistant,
                        text: "2人分の手順です。まず、ほうれん草を3cm幅に切って",
                        isStreaming: true
                    )
                ],
                tokensPerSecond: 18.4,
                memoryGB: 3.1,
                cpuPercent: 72,
                timeToFirstToken: 0.8,
                isGenerating: true
            ),
            ChatThread(
                id: "thanks",
                title: "取引先へのお礼メール",
                section: "今日",
                messages: [
                    ChatMessage(role: .user, text: "取引先へのお礼メールを書いて"),
                    ChatMessage(
                        role: .assistant,
                        text: "件名：本日のお打ち合わせのお礼\n\n本日はお時間をいただきありがとうございました。お話しした内容を社内で共有し、来週はじめに案をお送りします。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 21.0,
                memoryGB: 2.6,
                cpuPercent: 41,
                timeToFirstToken: 0.6,
                isGenerating: false
            ),
            ChatThread(
                id: "receipt",
                title: "レシートの写真を読み取り",
                section: "今日",
                messages: [
                    ChatMessage(role: .user, text: "このレシートを読み取って", filename: "receipt.jpg"),
                    ChatMessage(
                        role: .assistant,
                        text: "合計 1,280円です。内訳は食材 860円、日用品 420円。日付は今日、支払いは現金です。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 16.2,
                memoryGB: 3.4,
                cpuPercent: 64,
                timeToFirstToken: 1.1,
                isGenerating: false
            ),
            ChatThread(
                id: "async",
                title: "Swiftの非同期処理について",
                section: "昨日",
                messages: [
                    ChatMessage(role: .user, text: "Swiftの非同期処理について教えて"),
                    ChatMessage(
                        role: .assistant,
                        text: "async/await は、待っている間も画面を止めずに処理を進める書き方です。重い仕事は Task の中で await し、結果が揃ってから表示を更新します。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 24.6,
                memoryGB: 2.2,
                cpuPercent: 38,
                timeToFirstToken: 0.4,
                isGenerating: false
            ),
            ChatThread(
                id: "kyoto",
                title: "京都2泊3日の持ち物",
                section: "昨日",
                messages: [
                    ChatMessage(role: .user, text: "京都2泊3日の持ち物を作って"),
                    ChatMessage(
                        role: .assistant,
                        text: "着替え2泊分、歩きやすい靴、折りたたみ傘、充電器、常備薬、身分証。朝夕は冷えるので薄手の羽織があると安心です。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 22.1,
                memoryGB: 2.2,
                cpuPercent: 33,
                timeToFirstToken: 0.5,
                isGenerating: false
            ),
            ChatThread(
                id: "english",
                title: "英文の自然な言い換え",
                section: "過去7日間",
                messages: [
                    ChatMessage(role: .user, text: "この英文をもっと自然にして"),
                    ChatMessage(
                        role: .assistant,
                        text: "もとの意味を保ったまま、会話でそのまま使える短い文に整えます。送りたい英文を貼ってください。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 19.4,
                memoryGB: 2.4,
                cpuPercent: 36,
                timeToFirstToken: 0.5,
                isGenerating: false
            ),
            ChatThread(
                id: "leaf",
                title: "植物の葉の写真、病気？",
                section: "過去7日間",
                messages: [
                    ChatMessage(role: .user, text: "この葉は病気？", filename: "leaf.jpg"),
                    ChatMessage(
                        role: .assistant,
                        text: "葉の縁に黄色い斑点があります。水のやりすぎか、うどんこ病の初期に似ています。風通しを良くして、患部の葉だけ様子を見るのが先です。",
                        showsActions: true
                    )
                ],
                tokensPerSecond: 15.8,
                memoryGB: 3.3,
                cpuPercent: 68,
                timeToFirstToken: 0.9,
                isGenerating: false
            )
        ]
        ModelCatalog.ensureModelsDirectory()
        refreshCustomModels()
    }

    var activeThread: ChatThread? {
        threads.first { $0.id == activeThreadID }
    }

    var activeModel: LocalModel? {
        models.first(where: \.isActive)
    }

    var usedGB: Double {
        models.filter(\.isOnDevice).reduce(0) { $0 + $1.sizeGB }
    }

    var freeGB: Double {
        max(0, totalCapacityGB - usedGB)
    }

    var usedFraction: Double {
        guard totalCapacityGB > 0 else { return 0 }
        return min(1, usedGB / totalCapacityGB)
    }

    var sections: [(title: String, threads: [ChatThread])] {
        let order = ["今日", "昨日", "過去7日間"]
        return order.compactMap { title in
            let items = threads.filter { $0.section == title }
            return items.isEmpty ? nil : (title, items)
        }
    }

    var installedModels: [LocalModel] {
        models.filter { $0.isOnDevice && matches($0) }
    }

    var availableModels: [LocalModel] {
        models.filter { !$0.isOnDevice && matches($0) }
    }

    var composerPlaceholder: String {
        activeThread == nil ? "Workhorseにメッセージ" : "続けて質問する"
    }

    var canSend: Bool {
        let hasText = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasText || !selectedPhotoIDs.isEmpty
    }

    func toggleSidebar() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            sidebarOpen.toggle()
        }
    }

    func closeSidebar() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            sidebarOpen = false
        }
    }

    func startNewChat() {
        cancelAllDownloads()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
            activeThreadID = nil
            draft = ""
            selectedPhotoIDs = []
            attachmentsOpen = false
            sidebarOpen = false
            monitorOpen = false
        }
    }

    func selectThread(_ id: String) {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
            activeThreadID = id
            sidebarOpen = false
            attachmentsOpen = false
            draft = ""
            selectedPhotoIDs = []
        }
    }

    func openModelLibrary() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.9)) {
            modelLibraryOpen = true
            sidebarOpen = false
        }
    }

    func closeModelLibrary() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
            modelLibraryOpen = false
        }
    }

    func toggleAttachments() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) {
            if attachmentsOpen {
                dismissAttachments()
            } else {
                if activeThreadID == nil && draft.isEmpty && selectedPhotoIDs.isEmpty {
                    draft = Self.demoPrompt
                    selectedPhotoIDs = [0, 1]
                    attachmentSource = .photos
                }
                attachmentsOpen = true
                monitorOpen = false
            }
        }
    }

    func dismissAttachments() {
        let untouchedDemo = activeThreadID == nil
            && draft == Self.demoPrompt
            && selectedPhotoIDs == [0, 1]
        attachmentsOpen = false
        if untouchedDemo {
            draft = ""
            selectedPhotoIDs = []
        }
    }

    func togglePhoto(_ id: Int) {
        if let index = selectedPhotoIDs.firstIndex(of: id) {
            selectedPhotoIDs.remove(at: index)
        } else if selectedPhotoIDs.count < 4 {
            selectedPhotoIDs.append(id)
        }
    }

    func openMonitor() {
        guard activeThread != nil else { return }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) {
            monitorOpen = true
            attachmentsOpen = false
        }
    }

    func closeMonitor() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
            monitorOpen = false
        }
    }

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend else { return }
        let photos = selectedPhotoIDs
        let prompt = text.isEmpty ? "この写真について教えて" : text
        let model = activeModel

        if activeThreadID == nil {
            let thread = ChatThread(
                id: UUID().uuidString,
                title: String(prompt.prefix(18)),
                section: "今日",
                messages: [],
                tokensPerSecond: 0,
                memoryGB: model?.sizeGB ?? 0,
                cpuPercent: 0,
                timeToFirstToken: 0,
                isGenerating: false
            )
            threads.insert(thread, at: 0)
            activeThreadID = thread.id
        }

        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        Task { await LlamaEngine.shared.cancel() }
        finishStreaming(at: index)
        threads[index].messages.append(
            ChatMessage(role: .user, text: prompt, photoIDs: photos)
        )
        threads[index].messages.append(
            ChatMessage(role: .assistant, text: "", isStreaming: true)
        )
        threads[index].isGenerating = true
        let threadID = threads[index].id
        let assistantIndex = threads[index].messages.count - 1
        let history = Array(threads[index].messages.dropLast())
        draft = ""
        selectedPhotoIDs = []
        withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) {
            attachmentsOpen = false
        }

        guard let model, engineReadyModelID == model.id, engineState == .ready else {
            setAssistantText(threadID: threadID, messageIndex: assistantIndex, text: generationGuidance())
            completeAssistant(threadID: threadID, messageIndex: assistantIndex)
            return
        }
        runGeneration(threadID: threadID, history: history, assistantIndex: assistantIndex, memoryGB: model.sizeGB)
    }

    func stopGenerating() {
        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        Task { await LlamaEngine.shared.cancel() }
        threads[index].isGenerating = false
        if let last = threads[index].messages.indices.last, threads[index].messages[last].isStreaming {
            threads[index].messages[last].isStreaming = false
            threads[index].messages[last].showsActions = true
            if threads[index].messages[last].text.isEmpty {
                threads[index].messages[last].text = "生成を停止しました。続きが必要なら、もう一度聞いてください。"
            }
        }
    }

    func regenerate() {
        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        guard let messageIndex = threads[index].messages.lastIndex(where: { $0.role == .assistant && $0.showsActions }),
              messageIndex == threads[index].messages.count - 1 else { return }
        Task { await LlamaEngine.shared.cancel() }
        threads[index].messages.remove(at: messageIndex)
        threads[index].messages.append(
            ChatMessage(role: .assistant, text: "", isStreaming: true)
        )
        threads[index].isGenerating = true
        let threadID = threads[index].id
        let assistantIndex = threads[index].messages.count - 1
        let history = Array(threads[index].messages.dropLast())
        let model = activeModel
        guard let model, engineReadyModelID == model.id, engineState == .ready else {
            setAssistantText(threadID: threadID, messageIndex: assistantIndex, text: generationGuidance())
            completeAssistant(threadID: threadID, messageIndex: assistantIndex)
            return
        }
        runGeneration(threadID: threadID, history: history, assistantIndex: assistantIndex, memoryGB: model.sizeGB)
    }

    func activateModel(_ id: String) {
        guard let targetIndex = models.firstIndex(where: { $0.id == id }),
              models[targetIndex].isOnDevice,
              let fileName = models[targetIndex].fileName else { return }
        if models[targetIndex].isActive, engineReadyModelID == id, engineState == .ready { return }

        for index in models.indices {
            if models[index].isActive {
                models[index].state = .saved
            }
            if models[index].id == id {
                models[index].state = .active
            }
        }
        engineReadyModelID = nil
        engineError = nil
        engineState = .loading

        let fileURL = Self.modelFileURL(fileName)
        Task {
            do {
                try await LlamaEngine.shared.load(modelURL: fileURL, modelID: id)
                engineReadyModelID = id
                engineState = .ready
                engineError = nil
            } catch {
                for index in models.indices where models[index].isActive || models[index].id == id {
                    if models[index].downloadProgress == nil {
                        models[index].state = .saved
                    }
                }
                engineReadyModelID = nil
                engineState = .failed
                engineError = error.localizedDescription
            }
        }
    }

    func obtainModel(_ id: String) {
        guard let index = models.firstIndex(where: { $0.id == id }) else { return }
        switch models[index].state {
        case .downloading:
            cancelDownload(modelID: id)
        case .available:
            guard models[index].downloadURL != nil, models[index].fileName != nil else { return }
            models[index].state = .downloading(0)
            startDownload(modelID: id)
        default:
            return
        }
    }

    func deleteModel(_ id: String) {
        guard let index = models.firstIndex(where: { $0.id == id }),
              models[index].isOnDevice,
              let fileName = models[index].fileName else { return }

        let wasActive = models[index].isActive || engineReadyModelID == id
        let fileURL = Self.modelFileURL(fileName)

        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
        } catch {
            engineError = error.localizedDescription
            return
        }

        if wasActive {
            if let activeIdx = threads.firstIndex(where: { $0.id == activeThreadID }),
               threads[activeIdx].isGenerating {
                finishStreaming(at: activeIdx)
            }
            engineReadyModelID = nil
            engineState = .idle
            engineError = nil
            Task { await LlamaEngine.shared.unload() }
        }

        if models[index].isCustom {
            models.remove(at: index)
        } else {
            models[index].state = .available
        }
    }

    private func matches(_ model: LocalModel) -> Bool {
        switch filter {
        case .all: true
        case .saved: model.isOnDevice
        case .vision: model.supportsImage
        case .light: model.lightweight
        }
    }

    private static func makeModels() -> [LocalModel] {
        ModelCatalog.definitions.map { definition in
            let fileURL = ModelCatalog.fileURL(for: definition.fileName)
            let exists = FileManager.default.fileExists(atPath: fileURL.path)
            return LocalModel(
                id: definition.id,
                name: definition.name,
                vendor: definition.vendor,
                sizeGB: definition.sizeGB,
                supportsImage: definition.supportsImage,
                fileName: definition.fileName,
                downloadURL: definition.downloadURL,
                isCustom: false,
                state: exists ? .saved : .available
            )
        }
    }

    func refreshCustomModels() {
        let catalogFileNames = Set(ModelCatalog.definitions.map(\.fileName))
        let files = (try? FileManager.default.contentsOfDirectory(
            at: ModelCatalog.modelsDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]
        )) ?? []

        for file in files where file.pathExtension.lowercased() == "gguf" {
            let fileName = file.lastPathComponent
            guard !catalogFileNames.contains(fileName) else { continue }
            let id = "custom-\(fileName)"
            if let index = models.firstIndex(where: { $0.id == id }) {
                models[index].state = .saved
            } else {
                models.append(LocalModel(
                    id: id,
                    name: ModelCatalog.displayName(for: fileName),
                    vendor: "Custom",
                    sizeGB: ModelCatalog.fileSizeGB(fileName),
                    supportsImage: false,
                    fileName: fileName,
                    downloadURL: nil,
                    isCustom: true,
                    state: .saved
                ))
            }
        }

        models.removeAll { model in
            guard model.isCustom, let fileName = model.fileName else { return false }
            return !FileManager.default.fileExists(atPath: Self.modelFileURL(fileName).path)
        }
    }

    private static func modelFileURL(_ fileName: String) -> URL {
        ModelCatalog.fileURL(for: fileName)
    }

    private func startDownload(modelID: String) {
        guard let index = models.firstIndex(where: { $0.id == modelID }),
              let url = models[index].downloadURL,
              let fileName = models[index].fileName else { return }
        let destination = Self.modelFileURL(fileName)
        let task = urlSession.downloadTask(with: url) { [weak self] temporaryURL, response, error in
            var moveError: Error?
            var succeeded = false

            if error == nil,
               let temporaryURL,
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode) {
                do {
                    ModelCatalog.ensureModelsDirectory()
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try FileManager.default.removeItem(at: destination)
                    }
                    try FileManager.default.moveItem(at: temporaryURL, to: destination)
                    succeeded = true
                } catch {
                    moveError = error
                }
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.downloadTasks[modelID] = nil
                self.downloadObservations[modelID]?.invalidate()
                self.downloadObservations[modelID] = nil

                if let error {
                    self.failDownload(modelID: modelID)
                    self.engineError = error.localizedDescription
                    return
                }
                if let moveError {
                    self.failDownload(modelID: modelID)
                    self.engineError = moveError.localizedDescription
                    return
                }
                guard succeeded else {
                    self.failDownload(modelID: modelID)
                    self.engineError = "モデルのダウンロードに失敗しました。"
                    return
                }
                if let current = self.models.firstIndex(where: { $0.id == modelID }) {
                    self.models[current].state = .saved
                }
            }
        }
        downloadTasks[modelID] = task
        downloadObservations[modelID] = task.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            let value = progress.fractionCompleted
            Task { @MainActor [weak self] in
                self?.updateDownloadProgress(modelID: modelID, progress: value)
            }
        }
        task.resume()
    }

    private func updateDownloadProgress(modelID: String, progress: Double) {
        guard let index = models.firstIndex(where: { $0.id == modelID }) else { return }
        guard case .downloading = models[index].state else { return }
        let clamped = min(0.99, max(0.01, progress))
        models[index].state = .downloading(clamped)
    }

    private func failDownload(modelID: String) {
        guard let index = models.firstIndex(where: { $0.id == modelID }) else { return }
        if models[index].downloadProgress != nil {
            models[index].state = .available
        }
    }

    private func cancelDownload(modelID: String) {
        downloadTasks[modelID]?.cancel()
        downloadObservations[modelID]?.invalidate()
        downloadTasks[modelID] = nil
        downloadObservations[modelID] = nil
        if let index = models.firstIndex(where: { $0.id == modelID }), models[index].downloadProgress != nil {
            models[index].state = .available
        }
    }

    private func cancelAllDownloads() {
        for id in Array(downloadTasks.keys) {
            cancelDownload(modelID: id)
        }
    }

    private func generationGuidance() -> String {
        switch engineState {
        case .loading:
            return "モデルを読み込んでいます。完了後にもう一度送信してください。"
        case .failed:
            return "モデルを読み込めませんでした。\(engineError ?? "モデルライブラリで状態を確認してください。")"
        case .idle, .ready:
            return "モデルがありません。モデルライブラリからGGUFモデルをダウンロードして有効化してください。"
        }
    }

    private func runGeneration(threadID: String, history: [ChatMessage], assistantIndex: Int, memoryGB: Double) {
        let chatMessages = history.suffix(8).map { message in
            let rawContent: String
            if message.role == .assistant {
                let parsed = ThoughtParser.parse(message.text)
                rawContent = parsed.answer.isEmpty ? message.text : parsed.answer
            } else {
                rawContent = message.text
            }
            return LlamaChatMessage(
                role: message.role == .user ? "user" : "assistant",
                content: String(rawContent.prefix(1500))
            )
        }
        Task {
            do {
                let stream = await LlamaEngine.shared.generate(messages: chatMessages, maxTokens: 2048)
                for try await event in stream {
                    guard let current = threads.firstIndex(where: { $0.id == threadID }),
                          threads[current].isGenerating,
                          threads[current].messages.indices.contains(assistantIndex),
                          threads[current].messages[assistantIndex].isStreaming else { return }
                    switch event {
                    case .token(let piece):
                        threads[current].messages[assistantIndex].text += piece
                    case .finished(let stats):
                        threads[current].tokensPerSecond = stats.tokensPerSecond
                        threads[current].timeToFirstToken = stats.timeToFirstToken
                        threads[current].memoryGB = memoryGB
                    }
                }
                completeAssistant(threadID: threadID, messageIndex: assistantIndex)
            } catch is CancellationError {
                completeAssistant(threadID: threadID, messageIndex: assistantIndex)
            } catch {
                guard let current = threads.firstIndex(where: { $0.id == threadID }),
                      threads[current].isGenerating,
                      threads[current].messages.indices.contains(assistantIndex) else { return }
                threads[current].messages[assistantIndex].text = "生成に失敗しました: \(error.localizedDescription)"
                completeAssistant(threadID: threadID, messageIndex: assistantIndex)
            }
        }
    }

    private func setAssistantText(threadID: String, messageIndex: Int, text: String) {
        guard let index = threads.firstIndex(where: { $0.id == threadID }),
              threads[index].messages.indices.contains(messageIndex) else { return }
        threads[index].messages[messageIndex].text = text
    }

    private func completeAssistant(threadID: String, messageIndex: Int) {
        guard let index = threads.firstIndex(where: { $0.id == threadID }),
              threads[index].messages.indices.contains(messageIndex) else { return }
        threads[index].isGenerating = false
        threads[index].messages[messageIndex].isStreaming = false
        threads[index].messages[messageIndex].showsActions = true
        if threads[index].messages[messageIndex].text.isEmpty {
            threads[index].messages[messageIndex].text = "生成を停止しました。"
        }
    }

    private func finishStreaming(at index: Int) {
        threads[index].isGenerating = false
        for messageIndex in threads[index].messages.indices where threads[index].messages[messageIndex].isStreaming {
            threads[index].messages[messageIndex].isStreaming = false
            threads[index].messages[messageIndex].showsActions = true
            if threads[index].messages[messageIndex].text.isEmpty {
                threads[index].messages[messageIndex].text = "生成を停止しました。"
            }
        }
    }
}
