import AVFoundation
import Combine

/// Captures the default microphone with AVAudioEngine (not AVAudioRecorder) so
/// the same tap callback can both write a WAV to disk and compute a live RMS
/// level for the waveform view.
@MainActor
final class AudioRecorder: ObservableObject {
    /// Live microphone level (0...1) for the waveform view.
    @Published var audioLevel: Float = 0

    private let engine = AVAudioEngine()
    private var file: AVAudioFile?
    private(set) var currentURL: URL?
    private var isRecording = false

    func startRecording() throws {
        let input = engine.inputNode
        let format = input.inputFormat(forBus: 0)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("voicedictation-\(Int(Date().timeIntervalSince1970)).wav")
        let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
        self.file = audioFile
        self.currentURL = url

        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            try? audioFile.write(from: buffer)

            guard let channels = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            guard frames > 0 else { return }
            let samples = channels[0]
            var sum: Float = 0
            for i in 0..<frames { let s = samples[i]; sum += s * s }
            let rms = (sum / Float(frames)).squareRoot()
            let level = min(rms * 50, 1.0)

            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.audioLevel = level }
            }
        }

        engine.prepare()
        try engine.start()
        isRecording = true
        log("Recording started -> \(url.lastPathComponent)")
    }

    /// Stops recording and returns the WAV URL (nil if nothing was recorded).
    @discardableResult
    func stopRecording() -> URL? {
        guard isRecording else { return currentURL }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        file = nil
        isRecording = false
        audioLevel = 0
        log("Recording stopped")
        return currentURL
    }

    func deleteRecording() {
        if let url = currentURL { try? FileManager.default.removeItem(at: url) }
        currentURL = nil
    }
}
