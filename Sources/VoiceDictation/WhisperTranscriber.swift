import Foundation
import WhisperKit

/// On-device English speech-to-text via WhisperKit (Core ML → Apple Neural
/// Engine). An `actor` so inference runs off the main thread. Minimal build:
/// fixed `base.en` model, no translation, no language detection, no warm-up.
actor WhisperTranscriber {
    private var loadTask: Task<WhisperKit, Error>?

    private func ensureLoaded() -> Task<WhisperKit, Error> {
        if let task = loadTask { return task }
        let task = Task { () -> WhisperKit in
            log("Loading Whisper model: base.en")
            let pipe = try await WhisperKit(WhisperKitConfig(model: "base.en"))
            log("Whisper model ready")
            return pipe
        }
        loadTask = task
        return task
    }

    func transcribe(audioPath: String) async throws -> String {
        let pipe = try await ensureLoaded().value
        let options = DecodingOptions(task: .transcribe, language: "en")
        let results = try await pipe.transcribe(audioPath: audioPath, decodeOptions: options)
        let text = results
            .map { $0.text }
            .joined(separator: " ")
            .replacingOccurrences(of: "[BLANK_AUDIO]", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriberError.noResults }
        log("Transcribed \(text.count) chars")
        return text
    }
}
