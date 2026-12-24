import Foundation
import SkyfallSession
import Testing
@testable import SkyfallApp

@MainActor @Suite struct VoiceHealthTests {
    @Test("The message about missing models goes once they are installed; other errors stay")
    func clearMissing() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("none-\(UUID().uuidString)")
        var snapshot = SessionSnapshot()
        snapshot.apply(.error("voice stack unavailable"))
        VoiceHealth().process(.error("voice stack unavailable"), snapshot: &snapshot, modelsRoot: root)
        #expect(snapshot.statusText?.contains("not installed") == true)
        VoiceHealth.clearMissing(&snapshot)
        #expect(snapshot.statusText == nil)
        #expect(!snapshot.statusIsError)

        snapshot.apply(.error("microphone failed to start"))
        VoiceHealth.clearMissing(&snapshot)
        #expect(snapshot.statusIsError)
    }

    @Test("FluidVoice's model is offered only where it is, or was chosen")
    func fluidChoice() {
        #expect(!VoiceEngineKind.choices(chosen: .parakeet, hasFluidModel: false).contains(.fluidVoice))
        #expect(VoiceEngineKind.choices(chosen: .parakeet, hasFluidModel: true).contains(.fluidVoice))
        #expect(VoiceEngineKind.choices(chosen: .fluidVoice, hasFluidModel: false).contains(.fluidVoice))
    }

    @Test("Skyfall does not offer to download FluidVoice's model")
    func fluidMissing() {
        let alone = VoiceHealth.missingMessage(["FluidVoice speech model"])
        #expect(alone.contains("in FluidVoice"))
        let both = VoiceHealth.missingMessage(["voice detector", "FluidVoice speech model"])
        #expect(both.contains("voice detector"))
        #expect(!both.contains("FluidVoice"))
    }
}
