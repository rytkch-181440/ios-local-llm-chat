import Foundation
import Testing
@testable import Workhorse

@Suite("ModelCatalog Tests")
struct ModelCatalogTests {
    @Test("Standard definitions contain expected models")
    func standardDefinitions() {
        #expect(ModelCatalog.definitions.count == 5)

        let gemma = ModelCatalog.definitions.first { $0.id == "gemma4-e2b-it" }
        #expect(gemma != nil)
        #expect(gemma?.name == "Gemma 4 E2B IT")
        #expect(gemma?.vendor == "Google")
        #expect(gemma?.sizeGB == 9.31)
        #expect(gemma?.supportsImage == false)
        #expect(gemma?.fileName == "gemma-4-E2B-it-BF16.gguf")
        #expect(gemma?.downloadURL?.absoluteString.contains("gemma-4-E2B-it-BF16.gguf") == true)

        let qwen = ModelCatalog.definitions.first { $0.id == "qwen35-08b" }
        #expect(qwen != nil)
        #expect(qwen?.name == "Qwen3.5 0.8B")
        #expect(qwen?.vendor == "Qwen")
        #expect(qwen?.sizeGB == 1.56)
        #expect(qwen?.supportsImage == false)
        #expect(qwen?.fileName == "Qwen3.5-0.8B-BF16.gguf")
        #expect(qwen?.downloadURL?.absoluteString.contains("Qwen3.5-0.8B-BF16.gguf") == true)

        let granite = ModelCatalog.definitions.first { $0.id == "granite-4.2-3b" }
        #expect(granite?.name == "Granite 4.2 3B")
        #expect(granite?.vendor == "IBM")
        #expect(granite?.sizeGB == 3.89)
        #expect(granite?.fileName == "granite-4.2-3b-Q8_0.gguf")
        #expect(granite?.downloadURL?.absoluteString == "https://huggingface.co/ibm-granite/granite-4.2-3b-GGUF/resolve/main/granite-4.2-3b-Q8_0.gguf")

        let dflashFlash = ModelCatalog.definitions.first { $0.id == "dflash-qwen38-flash-next" }
        #expect(dflashFlash?.name == "DFlash Qwen3.8 Flash Next")
        #expect(dflashFlash?.vendor == "Qwen")
        #expect(dflashFlash?.sizeGB == 1.22)
        #expect(dflashFlash?.fileName == "dflash-Qwen3.8-Flash-Next-BF16.gguf")
        #expect(dflashFlash?.downloadURL?.absoluteString == "https://huggingface.co/ggml-org/Qwen3.8-Flash-Next-GGUF/resolve/main/dflash-Qwen3.8-Flash-Next-BF16.gguf")

        let dflash27B = ModelCatalog.definitions.first { $0.id == "dflash-qwen38-27b" }
        #expect(dflash27B?.name == "DFlash Qwen3.8 27B")
        #expect(dflash27B?.vendor == "Qwen")
        #expect(dflash27B?.sizeGB == 3.86)
        #expect(dflash27B?.fileName == "dflash-Qwen3.8-27B-BF16.gguf")
        #expect(dflash27B?.downloadURL?.absoluteString == "https://huggingface.co/ggml-org/Qwen3.8-27B-GGUF/resolve/main/dflash-Qwen3.8-27B-BF16.gguf")
    }

    @Test("modelsDirectory and fileURL construct valid paths")
    func directoryAndFileURL() {
        #expect(ModelCatalog.modelsDirectory.lastPathComponent == "Models")
        let url = ModelCatalog.fileURL(for: "sample.gguf")
        #expect(url.lastPathComponent == "sample.gguf")
        #expect(url.deletingLastPathComponent() == ModelCatalog.modelsDirectory)
    }

    @Test("displayName strips path and extension")
    func displayName() {
        #expect(ModelCatalog.displayName(for: "my-model-Q4_0.gguf") == "my-model-Q4_0")
        #expect(ModelCatalog.displayName(for: "plain") == "plain")
        #expect(ModelCatalog.displayName(for: "/tmp/nested/test.model.gguf") == "test.model")
    }

    @Test("ensureModelsDirectory and fileSizeGB work for missing and existing files")
    func ensureDirectoryAndFileSize() throws {
        ModelCatalog.ensureModelsDirectory()
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: ModelCatalog.modelsDirectory.path, isDirectory: &isDirectory)
        #expect(exists)
        #expect(isDirectory.boolValue)

        let missingName = "non-existent-\(UUID().uuidString).gguf"
        #expect(ModelCatalog.fileSizeGB(missingName) == 0)

        let tempName = "test-size-\(UUID().uuidString).gguf"
        let tempURL = ModelCatalog.fileURL(for: tempName)
        let bytes = Data(repeating: 0xAB, count: 1_000_000)
        try bytes.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let sizeGB = ModelCatalog.fileSizeGB(tempName)
        #expect(abs(sizeGB - 0.001) < 0.0001)
    }
}
