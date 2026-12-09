import SwiftUI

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
    private var downloadTask: Task<Void, Never>?

    init() {
        models = [
            LocalModel(id: "gemma", name: "Gemma 3n E4B", vendor: "Google", sizeGB: 4.4, supportsImage: true, state: .active),
            LocalModel(id: "qwen", name: "Qwen3 4B", vendor: "Alibaba", sizeGB: 2.5, supportsImage: false, state: .saved),
            LocalModel(id: "llama", name: "Llama 3.2 3B", vendor: "Meta", sizeGB: 2.0, supportsImage: false, state: .saved),
            LocalModel(id: "smol", name: "SmolVLM 2.2B", vendor: "Hugging Face", sizeGB: 1.5, supportsImage: true, state: .downloading(0.62)),
            LocalModel(id: "phi", name: "Phi-4 mini", vendor: "Microsoft", sizeGB: 2.4, supportsImage: false, state: .available)
        ]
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
    }

    var activeThread: ChatThread? {
        threads.first { $0.id == activeThreadID }
    }

    var activeModel: LocalModel {
        models.first(where: \.isActive) ?? models[0]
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
        downloadTask?.cancel()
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

        if activeThreadID == nil {
            let thread = ChatThread(
                id: UUID().uuidString,
                title: String(prompt.prefix(18)),
                section: "今日",
                messages: [],
                tokensPerSecond: 18.4,
                memoryGB: 3.1,
                cpuPercent: 72,
                timeToFirstToken: 0.8,
                isGenerating: false
            )
            threads.insert(thread, at: 0)
            activeThreadID = thread.id
        }

        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        finishStreaming(at: index)
        threads[index].messages.append(
            ChatMessage(role: .user, text: prompt, photoIDs: photos)
        )
        let reply = cannedReply(for: prompt, hasPhotos: !photos.isEmpty)
        threads[index].messages.append(
            ChatMessage(role: .assistant, text: "", isStreaming: true)
        )
        threads[index].isGenerating = true
        let threadID = threads[index].id
        draft = ""
        selectedPhotoIDs = []
        withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) {
            attachmentsOpen = false
        }

        Task {
            try? await Task.sleep(for: .milliseconds(700))
            guard let current = threads.firstIndex(where: { $0.id == threadID }) else { return }
            guard threads[current].isGenerating,
                  let last = threads[current].messages.indices.last,
                  threads[current].messages[last].isStreaming else { return }
            threads[current].messages[last].text = reply
            try? await Task.sleep(for: .milliseconds(500))
            guard let done = threads.firstIndex(where: { $0.id == threadID }) else { return }
            guard threads[done].isGenerating else { return }
            if let last = threads[done].messages.indices.last, threads[done].messages[last].isStreaming {
                threads[done].messages[last].isStreaming = false
                threads[done].messages[last].showsActions = true
            }
            threads[done].isGenerating = false
        }
    }

    func stopGenerating() {
        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        threads[index].isGenerating = false
        if let last = threads[index].messages.indices.last, threads[index].messages[last].isStreaming {
            threads[index].messages[last].isStreaming = false
            threads[index].messages[last].showsActions = true
            if threads[index].messages[last].text.isEmpty {
                threads[index].messages[last].text = "生成を停止しました。続きが必要なら、もう一度聞いてください。"
            } else if threads[index].id == "fridge" {
                threads[index].messages[last].text = "2人分の手順です。まず、ほうれん草を3cm幅に切ります。卵2個を溶き、塩をひとつまみ。中火でベーコンを炒め、玉ねぎ、ほうれん草の順に加えて卵を流し入れます。"
            }
        }
    }

    func regenerate() {
        guard let index = threads.firstIndex(where: { $0.id == activeThreadID }) else { return }
        guard let messageIndex = threads[index].messages.lastIndex(where: { $0.role == .assistant && $0.showsActions }) else { return }
        let original = threads[index].messages[messageIndex].text
        threads[index].messages[messageIndex].isStreaming = true
        threads[index].messages[messageIndex].showsActions = false
        threads[index].isGenerating = true
        let threadID = threads[index].id
        Task {
            try? await Task.sleep(for: .milliseconds(800))
            guard let current = threads.firstIndex(where: { $0.id == threadID }) else { return }
            guard threads[current].messages.indices.contains(messageIndex) else { return }
            threads[current].messages[messageIndex].text = original
            threads[current].messages[messageIndex].isStreaming = false
            threads[current].messages[messageIndex].showsActions = true
            threads[current].isGenerating = false
        }
    }

    func activateModel(_ id: String) {
        guard let target = models.first(where: { $0.id == id }), target.isOnDevice else { return }
        for index in models.indices {
            if models[index].isActive {
                models[index].state = .saved
            }
            if models[index].id == id {
                models[index].state = .active
            }
        }
    }

    func obtainModel(_ id: String) {
        guard let index = models.firstIndex(where: { $0.id == id }) else { return }
        switch models[index].state {
        case .available:
            models[index].state = .downloading(0.08)
        case .downloading(let value):
            models[index].state = .downloading(value)
        default:
            return
        }
        let modelID = id
        downloadTask?.cancel()
        downloadTask = Task {
            while true {
                try? await Task.sleep(for: .milliseconds(160))
                if Task.isCancelled { return }
                guard let current = models.firstIndex(where: { $0.id == modelID }) else { return }
                guard let progress = models[current].downloadProgress else { return }
                let next = min(1, progress + 0.06)
                if next >= 1 {
                    models[current].state = .saved
                    return
                }
                models[current].state = .downloading(next)
            }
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

    private func cannedReply(for prompt: String, hasPhotos: Bool) -> String {
        if prompt.contains("違い") && hasPhotos {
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
        if prompt.contains("写真") || hasPhotos {
            return "写真は端末の外に出していません。写っているものの色と形から、内容をこの端末の中だけで説明できます。知りたい点を一言足すと、さらに絞れます。"
        }
        return "了解しました。この端末の中だけで考えます。\n\(prompt)"
    }
}
