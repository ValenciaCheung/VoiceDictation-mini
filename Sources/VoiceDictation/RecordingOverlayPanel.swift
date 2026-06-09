import AppKit
import SwiftUI

/// Frosted-glass HUD pinned to the bottom-center of the main screen. A
/// non-activating borderless panel so it never steals focus from the target app
/// and is visible across Spaces / fullscreen apps.
final class RecordingOverlayPanel: NSPanel {
    init(stateStore: DictationStateStore, audioRecorder: AudioRecorder) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 64),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false

        let content = OverlayContentView(stateStore: stateStore, audioRecorder: audioRecorder)
        let host = NSHostingView(rootView: content)
        host.frame = contentView?.bounds ?? .zero
        host.autoresizingMask = [.width, .height]
        contentView?.addSubview(host)

        positionAtBottomCenter()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func positionAtBottomCenter() {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(
            x: visible.midX - frame.width / 2,
            y: visible.minY + 80 // 80pt above the Dock
        )
        setFrameOrigin(origin)
    }

    func show() {
        positionAtBottomCenter()
        orderFrontRegardless()
    }

    func hide() {
        orderOut(nil)
    }
}
