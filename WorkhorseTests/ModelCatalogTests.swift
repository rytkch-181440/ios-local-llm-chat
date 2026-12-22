import Foundation
import Testing
@testable import Workhorse

@Suite("ModelCatalog Tests")
struct ModelCatalogTests {
    @Test("Standard definitions contain expected models")
    func standardDefinitions() {
        #expect(ModelCatalog.definitions.count == 2)

        let gemma = ModelCatalog.definitions.first { $0.id == "gemma4-e2b-it" }
        #expect(gemma != nil)
        #expect(gemma?.name == "Gemma 4 E2B IT")
        #expect(gemma?.vendor == "Google")
        #expect(gemma?.sizeGB == 2.84)
        #expect(gemma?.supportsImage == false)
        #expect(gemma?.fileName == "gemma-4-E2B-it-Q4_0.gguf")
        #expect(gemma?.downloadURL?.absoluteString.contains("gemma-4-E2B-it-Q4_0.gguf") == true)

        let qwen = ModelCatalog.definitions.first { $0.id == "qwen35-08b" }
        #expect(qwen != nil)
        #expect(qwen?.name == "Qwen3.5 0.8B")
        #expect(qwen?.vendor == "Qwen")
        #expect(qwen?.sizeGB == 0.56)
        #expect(qwen?.supportsImage == false)
        #expect(qwen?.fileName == "Qwen3.5-0.8B-Q4_0.gguf")
        #expect(qwen?.downloadURL?.absoluteString.contains("Qwen3.5-0.8B-Q4_0.gguf") == true)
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
