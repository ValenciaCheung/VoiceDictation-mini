import Foundation

/// Errors surfaced by the dictation pipeline.
enum DictationError: Error {
    case noAccessibilityPermission
}

/// Thrown by WhisperTranscriber when there is nothing to transcribe.
enum TranscriberError: Error {
    case noResults
}
