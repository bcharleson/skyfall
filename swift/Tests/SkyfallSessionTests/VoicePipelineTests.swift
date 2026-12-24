import Foundation
import Testing
import SkyfallCore
@testable import SkyfallSession

// ---------------------------------------------------------------------------
// Voice pipeline — WAV replay through UnifiedVoiceSession for both engines.
// ---------------------------------------------------------------------------

// The voice models and Apple's speech assets are not in the repository, so a
// clean machine such as a CI runner skips these instead of failing.
private let hasParakeet = FileManager.default.fileExists(
    atPath: SkyfallCore.repoRoot().appendingPathComponent("models/voice/sherpa-onnx").path
)
private let onCI = ProcessInfo.processInfo.environment["CI"] != nil

@Suite struct VoicePipelineTests {
    private var repoRoot: URL { SkyfallCore.repoRoot() }
    private var fixtureWav: URL {
        repoRoot.appendingPathComponent("bench/voice/echo-reply.wav")
    }
    private var modelsRoot: URL {
        repoRoot.appendingPathComponent("models")
    }

    @Test(
        "Parakeet replay through the unified voice session returns a transcript",
        .enabled(if: hasParakeet, "needs the voice models in models/voice")
    )
    func parakeetReplay() async throws {
        let driver = RealSession(
            micEnabled: false, modelsRoot: modelsRoot, voiceEngine: .parakeet
        )
        let text = try await driver.voiceCheck(wav: fixtureWav)
        #expect(!text.isEmpty)
    }

    /// SKYFALL_VOICE_CLIP=/path/to/speech.wav, on a Mac with FluidVoice's model
    /// and Skyfall's own voice detector.
    @Test(
        "FluidVoice's model replays through the unified voice session",
        .enabled(if: VoiceEngineKind.hasFluidModel && ProcessInfo.processInfo.environment["SKYFALL_VOICE_CLIP"] != nil)
    )
    func fluidReplay() async throws {
        let clip = try #require(ProcessInfo.processInfo.environment["SKYFALL_VOICE_CLIP"])
        let driver = RealSession(micEnabled: false, modelsRoot: SkyfallCore.modelRoot(), voiceEngine: .fluidVoice)
        let text = try await driver.voiceCheck(wav: URL(fileURLWithPath: clip))
        print("heard: \(text)")
        #expect(!text.isEmpty)
    }

    @Test(
        "Apple SpeechAnalyzer replay through the unified voice session returns a transcript",
        .disabled(if: onCI, "CI runners do not have the speech assets")
    )
    func appleReplay() async throws {
        let driver = RealSession(
            micEnabled: false, modelsRoot: modelsRoot, voiceEngine: .appleSpeechAnalyzer
        )
        let text = try await driver.voiceCheck(wav: fixtureWav)
        #expect(!text.isEmpty)
    }
}
