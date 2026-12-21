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
            id: "gemma4-e2b-it",
            name: "Gemma 4 E2B IT",
            vendor: "Google",
            sizeGB: 2.84,
            supportsImage: false,
            fileName: "gemma-4-E2B-it-Q4_0.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-Q4_0.gguf")
        ),
        ModelDefinition(
            id: "qwen35-08b",
            name: "Qwen3.5 0.8B",
            vendor: "Qwen",
            sizeGB: 0.56,
            supportsImage: false,
            fileName: "Qwen3.5-0.8B-Q4_0.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF/resolve/main/Qwen3.5-0.8B-Q4_0.gguf")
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
