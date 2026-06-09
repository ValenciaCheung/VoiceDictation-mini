import AppKit
import SwiftUI

/// The central coordinator. @MainActor so every method runs on the main thread.
/// Minimal build: record → transcribe (base.en) → inject. No grammar fix, no
/// model picker, no translation, no licensing.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let stateStore = DictationStateStore()
    let audioRecorder = AudioRecorder()
    let transcriber = WhisperTranscriber()
    let textInjector = TextInjector()
    let hotkeyManager = HotkeyManager()
    var overlayPanel: RecordingOverlayPanel!

    /// The app that was frontmost when recording started — re-activated just
    /// before injection so Cmd+V lands in the right window.
    var targetApp: NSRunningApplication?

    private var statusItem: NSStatusItem!
    private var onboardingWindow: PermissionOnboardingWindow?
    private var isRecording = false
    private var autoIdleTask: Task<Void, Never>?

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // no Dock icon, no menu takeover
        setupStatusItem()
        overlayPanel = RecordingOverlayPanel(stateStore: stateStore, audioRecorder: audioRecorder)

        NotificationCenter.default.addObserver(
            self, selector: #selector(onboardingCompleted),
            name: .onboardingCompleted, object: nil
        )

        if UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") {
            startServices()
        } else {
            onboardingWindow = PermissionOnboardingWindow()
            onboardingWindow?.present()
        }
    }

    @objc private func onboardingCompleted() {
        onboardingWindow = nil
        startServices()
    }

    private func startServices() {
        hotkeyManager.onTrigger = { [weak self] in self?.handleHotkey() }
        hotkeyManager.register()
        log("Services started")
    }

    // MARK: Status bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "VoiceDictation")

        let menu = NSMenu()
        menu.addItem(withTitle: "Start / Stop Dictation", action: #selector(toggleFromMenu), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit VoiceDictation", action: #selector(quitApp), keyEquivalent: "q")
        for item in menu.items { item.target = self }
        statusItem.menu = menu
    }

    @objc private func toggleFromMenu() { handleHotkey() }
    @objc private func quitApp() { NSApplication.shared.terminate(nil) }

    // MARK: Pipeline

    private func handleHotkey() {
        if case .done = stateStore.state {
            dismissOverlay()
            return
        }
        if isRecording {
            stopAndHandleRecording()
            return
        }
        // Only start from a resting state, so presses can't stack up.
        switch stateStore.state {
        case .idle, .error:
            startRecording()
        default:
            log("Busy — ignoring hotkey (\(stateStore.state))")
        }
    }

    private func startRecording() {
        autoIdleTask?.cancel()
        targetApp = NSWorkspace.shared.frontmostApplication
        do {
            try audioRecorder.startRecording()
            isRecording = true
            stateStore.state = .recording
            overlayPanel.show()
        } catch {
            logError("Failed to start recording: \(error)")
            showError("Microphone unavailable")
        }
    }

    private func stopAndHandleRecording() {
        isRecording = false
        guard let url = audioRecorder.stopRecording() else {
            dismissOverlay()
            return
        }
        stateStore.state = .transcribing
        Task {
            do {
                let text = try await transcriber.transcribe(audioPath: url.path)
                await inject(text)
            } catch is TranscriberError {
                // Silence / no speech: just return to idle.
                audioRecorder.deleteRecording()
                dismissOverlay()
            } catch {
                logError("Transcription failed: \(error)")
                audioRecorder.deleteRecording()
                showError("Transcription failed")
            }
        }
    }

    private func inject(_ text: String) async {
        stateStore.state = .injecting(text: text)
        targetApp?.activate()
        try? await Task.sleep(nanoseconds: 250_000_000) // let target app focus
        do {
            let injected = try textInjector.inject(text)
            try? await Task.sleep(nanoseconds: 500_000_000) // settle
            audioRecorder.deleteRecording()
            if injected {
                autoIdle(after: 2)
            } else {
                stateStore.state = .done(text: text)
                autoIdle(after: 8)
            }
        } catch DictationError.noAccessibilityPermission {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
            stateStore.state = .done(text: text)
            autoIdle(after: 8)
        } catch {
            logError("Injection failed: \(error)")
            showError("Could not insert text")
        }
    }

    // MARK: Overlay helpers

    private func showError(_ message: String) {
        stateStore.state = .error(message: message)
        overlayPanel.show()
        autoIdle(after: 4)
    }

    private func autoIdle(after seconds: Double) {
        autoIdleTask?.cancel()
        autoIdleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.dismissOverlay()
        }
    }

    private func dismissOverlay() {
        autoIdleTask?.cancel()
        stateStore.state = .idle
        overlayPanel.hide()
    }
}
