import Foundation
import Testing
@testable import SkyfallVoice

@Suite struct FluidSpeechTests {
    private func folder(_ name: String, _ files: [String], in root: URL) throws {
        let directory = root.appendingPathComponent(name)
        for file in files {
            try FileManager.default.createDirectory(
                at: directory.appendingPathComponent(file), withIntermediateDirectories: true
            )
        }
    }

    @Test("Only complete models count, the best one first")
    func installed() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("fluid-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(FluidSpeechModel.installed(root: root).isEmpty)
        let parts = ["Preprocessor.mlmodelc", "Encoder.mlmodelc", "Decoder.mlmodelc", "parakeet_vocab.json"]
        try folder("parakeet-tdt-0.6b-v2-coreml", parts + ["JointDecision.mlmodelc"], in: root)
        // A download that is not finished.
        try folder("parakeet-tdt-0.6b-v3-coreml", parts, in: root)
        #expect(FluidSpeechModel.installed(root: root).map(\.name) == ["Parakeet TDT v2"])
        try folder("fluid-parakeet-pro-coreml", parts + ["JointDecision.mlmodelc"], in: root)
        #expect(FluidSpeechModel.installed(root: root).map(\.name) == ["Fluid Parakeet Pro", "Parakeet TDT v2"])
    }
}
