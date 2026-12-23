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
            sizeGB: 9.31,
            supportsImage: false,
            fileName: "gemma-4-E2B-it-BF16.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-BF16.gguf")
        ),
        ModelDefinition(
            id: "qwen35-08b",
            name: "Qwen3.5 0.8B",
            vendor: "Qwen",
            sizeGB: 1.56,
            supportsImage: false,
            fileName: "Qwen3.5-0.8B-BF16.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF/resolve/main/Qwen3.5-0.8B-BF16.gguf")
        ),
        ModelDefinition(
            id: "granite-4.2-3b",
            name: "Granite 4.2 3B",
            vendor: "IBM",
            sizeGB: 3.89,
            supportsImage: false,
            fileName: "granite-4.2-3b-Q8_0.gguf",
            downloadURL: URL(string: "https://huggingface.co/ibm-granite/granite-4.2-3b-GGUF/resolve/main/granite-4.2-3b-Q8_0.gguf")
        ),
        ModelDefinition(
            id: "dflash-qwen38-flash-next",
            name: "DFlash Qwen3.8 Flash Next",
            vendor: "Qwen",
            sizeGB: 1.22,
            supportsImage: false,
            fileName: "dflash-Qwen3.8-Flash-Next-BF16.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/Qwen3.8-Flash-Next-GGUF/resolve/main/dflash-Qwen3.8-Flash-Next-BF16.gguf")
        ),
        ModelDefinition(
            id: "dflash-qwen38-27b",
            name: "DFlash Qwen3.8 27B",
            vendor: "Qwen",
            sizeGB: 3.86,
            supportsImage: false,
            fileName: "dflash-Qwen3.8-27B-BF16.gguf",
            downloadURL: URL(string: "https://huggingface.co/ggml-org/Qwen3.8-27B-GGUF/resolve/main/dflash-Qwen3.8-27B-BF16.gguf")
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
