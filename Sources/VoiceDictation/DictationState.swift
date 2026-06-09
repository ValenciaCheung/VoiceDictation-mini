import Foundation
import Combine

/// The enum that drives all overlay UI.
///
///   idle ──hotkey──▶ recording ──hotkey──▶ transcribing
///        ──done──▶ injecting(text) ──ok──▶ idle (auto)
///        ──fail──▶ done(text)   (clipboard fallback)
///        ──any error──▶ error(message)
enum DictationState: Equatable {
    case idle
    case recording
    case transcribing
    case injecting(text: String)
    case done(text: String)
    case error(message: String)
}

/// Single source of truth for UI state, observed by the SwiftUI overlay.
@MainActor
final class DictationStateStore: ObservableObject {
    @Published var state: DictationState = .idle
}
