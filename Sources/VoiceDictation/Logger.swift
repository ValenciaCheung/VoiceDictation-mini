import Foundation

/// Thread-safe singleton logger that appends to ~/Library/VoiceDictation.log.
/// All file I/O runs on a dedicated serial, .utility-QoS queue so it never
/// blocks the caller. The source file name is captured at the call site via
/// #file (compile time).
final class Logger: @unchecked Sendable {
    static let shared = Logger()

    private let queue = DispatchQueue(label: "com.voicedictation.logger", qos: .utility)
    private let fileURL: URL
    private let formatter: DateFormatter

    private init() {
        fileURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/VoiceDictation.log")
        formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")
    }

    func write(_ message: String, level: String, file: String) {
        let name = (file as NSString).lastPathComponent.replacingOccurrences(of: ".swift", with: "")
        let ts = formatter.string(from: Date())
        let line = "[\(ts)] [\(level)] [\(name)] \(message)\n"
        print(line, terminator: "")
        queue.async { [fileURL] in
            guard let data = line.data(using: .utf8) else { return }
            if FileManager.default.fileExists(atPath: fileURL.path) {
                if let handle = try? FileHandle(forWritingTo: fileURL) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    try? handle.close()
                }
            } else {
                try? data.write(to: fileURL)
            }
        }
    }
}

// Free functions available globally so any file can log without ceremony.
func log(_ message: String, file: String = #file)      { Logger.shared.write(message, level: "INFO", file: file) }
func logInfo(_ message: String, file: String = #file)  { Logger.shared.write(message, level: "INFO", file: file) }
func logError(_ message: String, file: String = #file) { Logger.shared.write(message, level: "ERROR", file: file) }
