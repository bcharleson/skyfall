import ArgumentParser
import Foundation
import SkyfallCore
import SkyfallSession
import SkyfallVoice

// ---------------------------------------------------------------------------
// engines — Skyfall's own Parakeet next to the models FluidVoice downloaded
//
// Decodes whole clips, so voice detection plays no part: word error rate, clips
// without a mistake, and the time of a decode.
// ---------------------------------------------------------------------------

struct Engines: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "engines",
        abstract: "Compare the installed Parakeet models on 16 kHz clips."
    )

    @Option(help: "A folder of .wav files, each with its words in a .txt of the same name.")
    var clips: String

    @Option(help: "Skyfall's models folder.")
    var models: String = SkyfallCore.modelRoot().path

    @Option(help: "Only the models with this in their name, such as to measure the memory of one.")
    var only: String?

    @Flag(help: "Print every clip with a mistake.")
    var verbose = false

    func run() async throws {
        let folder = URL(fileURLWithPath: clips)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "wav" }.sorted { $0.path < $1.path }
        let set = try files.map { file in
            (
                name: file.lastPathComponent, samples: try WavFile.readMono16k(file).samples,
                words: try String(contentsOf: file.deletingPathExtension().appendingPathExtension("txt"), encoding: .utf8)
            )
        }
        guard !set.isEmpty else { throw ValidationError("No .wav files in \(clips).") }

        var candidates: [(name: String, load: () async throws -> (([Float]) async throws -> String))] = []
        candidates.append(("Skyfall Parakeet v3 int8", {
            let engine = try VoiceEngine(modelsRoot: URL(fileURLWithPath: models))
            return { try engine.recognizer.transcribe($0) }
        }))
        if peelListenDirectory(modelsRoot: URL(fileURLWithPath: models)) != nil {
            candidates.append(("Peel Listen 1", {
                let engine = try VoiceEngine(modelsRoot: URL(fileURLWithPath: models), model: .peelListen)
                return { try engine.recognizer.transcribe($0) }
            }))
        }
        for model in FluidSpeechModel.installed() {
            candidates.append((model.name, {
                let recognizer = try await FluidRecognizer(model: model)
                return { try await recognizer.transcribe($0) }
            }))
        }
        if let only { candidates.removeAll { !$0.name.localizedCaseInsensitiveContains(only) } }
        for candidate in candidates {
            let loadStarted = DispatchTime.now()
            let transcribe = try await candidate.load()
            let loadMs = elapsedMsPublic(loadStarted)
            var errors = 0.0, exact = 0
            var times = [Double]()
            for clip in set {
                let started = DispatchTime.now()
                let text = try await transcribe(clip.samples)
                times.append(elapsedMsPublic(started))
                let rate = wordErrorRate(reference: normalizeText(clip.words), hypothesis: normalizeText(text))
                errors += rate
                if rate == 0 { exact += 1 } else if verbose { print("  \(clip.name): \u{201C}\(text)\u{201D}") }
            }
            times.sort()
            print(String(
                format: "%@: %.1f %% wrong words, %d of %d clips right, decode %.0f ms (p95 %.0f), load %.0f ms",
                candidate.name, errors / Double(set.count) * 100, exact, set.count,
                times[times.count / 2], times[min(times.count - 1, times.count * 95 / 100)], loadMs
            ))
        }
    }
}
