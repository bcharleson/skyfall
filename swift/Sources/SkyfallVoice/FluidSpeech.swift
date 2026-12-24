import CoreML
import FluidAudio
import Foundation

// ---------------------------------------------------------------------------
// FluidSpeech — the Parakeet models FluidVoice has already downloaded
//
// FluidVoice keeps its Core ML models where the FluidAudio library puts them.
// Skyfall reads them there, through the same library (Apache-2.0): no second
// download, and the work is done by the Neural Engine. It never downloads,
// changes or removes anything in that folder, and has no code of FluidVoice,
// which is under the GPL.
// ---------------------------------------------------------------------------

/// One speech model in FluidAudio's folder.
public struct FluidSpeechModel: Equatable, Sendable {
    public let name: String
    public let directory: URL
    let version: AsrModelVersion
    /// The joint network; newer downloads name it differently.
    let joint: String

    /// In the order they are tried. `skyfall-voice-bench engines` finds them
    /// about equal on English commands; v2 knows only English.
    private static let known: [(folder: String, name: String, version: AsrModelVersion)] = [
        ("fluid-parakeet-pro-coreml", "Fluid Parakeet Pro", .v3),
        ("parakeet-tdt-0.6b-v3-coreml", "Parakeet TDT v3", .v3),
        ("parakeet-tdt-0.6b-v2-coreml", "Parakeet TDT v2", .v2),
    ]
    private static let parts = ["Preprocessor.mlmodelc", "Encoder.mlmodelc", "Decoder.mlmodelc", "parakeet_vocab.json"]
    private static let joints = ["JointDecisionv3.mlmodelc", "JointDecision.mlmodelc"]

    public static var defaultRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FluidAudio/Models")
    }

    /// The models that are complete on this Mac, the best one first.
    public static func installed(root: URL = defaultRoot) -> [FluidSpeechModel] {
        known.compactMap { folder, name, version in
            let directory = root.appendingPathComponent(folder)
            let isThere = { FileManager.default.fileExists(atPath: directory.appendingPathComponent($0).path) }
            guard parts.allSatisfy(isThere), let joint = joints.first(where: isThere) else { return nil }
            return FluidSpeechModel(name: name, directory: directory, version: version, joint: joint)
        }
    }
}

/// Decodes whole utterances, like `SherpaRecognizer`.
public final class FluidRecognizer: Sendable {
    public let model: FluidSpeechModel
    private let manager: AsrManager

    public init(model: FluidSpeechModel) async throws {
        self.model = model
        // The library's own loader wants the file names of its newest download.
        func part(_ name: String, _ units: MLComputeUnits) throws -> MLModel {
            let configuration = MLModelConfiguration()
            configuration.computeUnits = units
            return try MLModel(contentsOf: model.directory.appendingPathComponent(name), configuration: configuration)
        }
        let vocabulary = try JSONDecoder().decode(
            [String: String].self, from: Data(contentsOf: model.directory.appendingPathComponent("parakeet_vocab.json"))
        )
        let models = AsrModels(
            encoder: try part("Encoder.mlmodelc", .cpuAndNeuralEngine),
            preprocessor: try part("Preprocessor.mlmodelc", .cpuOnly),
            decoder: try part("Decoder.mlmodelc", .cpuAndNeuralEngine),
            joint: try part(model.joint, .cpuAndNeuralEngine),
            configuration: AsrModels.defaultConfiguration(),
            vocabulary: Dictionary(uniqueKeysWithValues: vocabulary.compactMap { id, token in Int(id).map { ($0, token) } }),
            version: model.version
        )
        manager = AsrManager(config: .default, models: models)
        try await manager.loadModels(models)
        // The first decode sets the Neural Engine up: not during a request.
        _ = try await transcribe([Float](repeating: 0, count: 16000))
    }

    /// Decode one utterance (mono float samples at 16 kHz).
    public func transcribe(_ samples: [Float]) async throws -> String {
        guard !samples.isEmpty else { return "" }
        // The same silence on both sides as for the other Parakeet; the
        // library also refuses very short audio.
        let edge = [Float](repeating: 0, count: SherpaRecognizer.edgeSilenceSamples)
        var state = try TdtDecoderState(decoderLayers: model.version.decoderLayers)
        return try await manager.transcribe(edge + samples + edge, decoderState: &state).text
    }
}
