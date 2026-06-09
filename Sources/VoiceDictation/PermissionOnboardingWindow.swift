import AppKit
import SwiftUI
import AVFoundation
import ApplicationServices

extension Notification.Name {
    static let onboardingCompleted = Notification.Name("com.voicedictation.onboardingCompleted")
}

/// Tracks live permission state for the onboarding UI.
@MainActor
final class OnboardingModel: ObservableObject {
    @Published var micGranted = false
    @Published var accessibilityGranted = false

    func refresh() {
        micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        accessibilityGranted = AXIsProcessTrusted()
    }
}

/// A blocking two-step onboarding window. It cannot be dismissed until both
/// microphone and accessibility permissions are granted.
@MainActor
final class PermissionOnboardingWindow: NSWindowController, NSWindowDelegate {
    private let model = OnboardingModel()
    private var pollTimer: Timer?

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 360),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to VoiceDictation"
        window.center()
        self.init(window: window)

        window.delegate = self
        window.contentView = NSHostingView(
            rootView: OnboardingView(model: model, onComplete: { [weak self] in self?.complete() })
        )
        model.refresh()
        startPolling()
    }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // Block close until onboarding is genuinely complete.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }

    // Accessibility has no callback API, so poll once a second.
    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.model.refresh() }
        }
    }

    private func complete() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        pollTimer?.invalidate()
        pollTimer = nil
        window?.close()
        NotificationCenter.default.post(name: .onboardingCompleted, object: nil)
    }
}

private struct OnboardingView: View {
    @ObservedObject var model: OnboardingModel
    let onComplete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("VoiceDictation")
                    .font(.system(size: 22, weight: .bold))
                Text("Press a hotkey, speak, and your words are typed into any app — fully on-device.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            permissionRow(
                step: 1,
                title: "Microphone",
                detail: "Needed to capture your speech.",
                granted: model.micGranted,
                action: requestMicrophone
            )

            permissionRow(
                step: 2,
                title: "Accessibility",
                detail: "Needed to type the transcribed text into other apps.",
                granted: model.accessibilityGranted,
                action: requestAccessibility
            )

            Spacer()

            HStack {
                Spacer()
                Button("Get Started") { onComplete() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!(model.micGranted && model.accessibilityGranted))
            }
        }
        .padding(24)
        .frame(width: 460, height: 360)
    }

    private func permissionRow(step: Int, title: String, detail: String,
                               granted: Bool, action: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(granted ? Color.green : Color.secondary.opacity(0.25))
                    .frame(width: 26, height: 26)
                if granted {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(step)").font(.system(size: 13, weight: .bold)).foregroundStyle(.primary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Text("Granted").font(.system(size: 11)).foregroundStyle(.green)
            } else {
                Button("Grant", action: action)
            }
        }
        .padding(12)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func requestMicrophone() {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            Task { @MainActor in
                model.micGranted = granted
                model.refresh()
            }
        }
    }

    private func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
