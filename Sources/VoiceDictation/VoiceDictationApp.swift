import SwiftUI

/// SwiftUI @main entry point. All real UI is driven by AppKit through
/// AppDelegate, so the Scene body is intentionally empty.
@main
struct VoiceDictationApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
