import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Inserts text into whatever app is focused. There is no public API to set the
/// value of another process's focused field reliably (AX set-value silently
/// no-ops in Terminal), so we put the text on the pasteboard and synthesize a
/// Cmd+V — which works universally in any app that supports paste.
struct TextInjector {
    /// Returns true if the synthetic paste was posted; false if it could not be
    /// (caller then shows the clipboard-fallback state). Throws
    /// `DictationError.noAccessibilityPermission` if not trusted.
    @discardableResult
    func inject(_ text: String) throws -> Bool {
        // 1. Clipboard first — so the text is recoverable even if paste fails.
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // 2. Accessibility is required to post synthetic key events.
        guard AXIsProcessTrusted() else {
            throw DictationError.noAccessibilityPermission
        }

        // 3. Build keystrokes from .hidSystemState so they look like real
        //    hardware — required for terminals that filter by event source.
        guard let source = CGEventSource(stateID: .hidSystemState) else { return false }
        let vKey = CGKeyCode(kVK_ANSI_V)
        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
            let keyUp   = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        else { return false }

        // 4. Cmd+V
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cgSessionEventTap)
        keyUp.post(tap: .cgSessionEventTap)
        return true
    }
}
