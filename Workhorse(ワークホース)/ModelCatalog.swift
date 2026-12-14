import Foundation

struct ModelDefinition: Equatable {
    let id: String
    let name: String
    let vendor: String
    let sizeGB: Double
    let supportsImage: Bool
    let fileName: String
    let downloadURL: URL?
}

enum ModelCatalog {
    static let modelsDirectory: URL = {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return documents.appendingPathComponent("Models", isDirectory: true)
    }()

    static let definitions: [ModelDefinition] = [
        ModelDefinition(
            id: "qwen25-05b",
            name: "Qwen2.5 0.5B Instruct",
            vendor: "Alibaba",
            sizeGB: 0.49,
            supportsImage: false,
            fileName: "qwen2.5-0.5b-instruct-q4_k_m.gguf",
            downloadURL: URL(string: "https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf")
        ),
        ModelDefinition(
            id: "qwen25-15b",
            name: "Qwen2.5 1.5B Instruct",
            vendor: "Alibaba",
            sizeGB: 1.12,
            supportsImage: false,
            fileName: "qwen2.5-1.5b-instruct-q4_k_m.gguf",
            downloadURL: URL(string: "https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf")
        ),
        ModelDefinition(
            id: "tinyllama",
            name: "TinyLlama 1.1B Chat",
            vendor: "TinyLlama",
            sizeGB: 0.64,
            supportsImage: false,
            fileName: "tinyllama-1.1b-chat-v1.0.Q4_0.gguf",
            downloadURL: URL(string: "https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_0.gguf")
        ),
        ModelDefinition(
            id: "llama32-1b",
            name: "Llama 3.2 1B Instruct",
            vendor: "Meta",
            sizeGB: 0.81,
            supportsImage: false,
            fileName: "Llama-3.2-1B-Instruct-Q4_K_M.gguf",
            downloadURL: URL(string: "https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_K_M.gguf")
        )
    ]

    static func fileURL(for fileName: String) -> URL {
        modelsDirectory.appendingPathComponent(fileName)
    }

    static func displayName(for fileName: String) -> String {
        URL(fileURLWithPath: fileName).deletingPathExtension().lastPathComponent
    }

    static func fileSizeGB(_ fileName: String) -> Double {
        let url = fileURL(for: fileName)
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else { return 0 }
        return size.doubleValue / 1_000_000_000
    }

    static func ensureModelsDirectory() {
        try? FileManager.default.createDirectory(at: modelsDirectory, withIntermediateDirectories: true)
    }
}
