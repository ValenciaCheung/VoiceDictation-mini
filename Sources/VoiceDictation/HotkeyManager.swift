import AppKit
import Carbon
import Carbon.HIToolbox

private extension OSType {
    init(fourCharCode s: String) {
        var result: UInt32 = 0
        for byte in s.utf8.prefix(4) { result = (result << 8) + UInt32(byte) }
        self = result
    }
}

/// Registers a single global hotkey (⌥Space) via Carbon and calls `onTrigger`
/// on the main thread on each press.
final class HotkeyManager {
    var onTrigger: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    func register() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: OSType(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData -> OSStatus in
            if let userData {
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { manager.onTrigger?() }
            }
            return noErr
        }, 1, &eventType, selfPtr, &eventHandler)

        let hotKeyID = EventHotKeyID(signature: OSType(fourCharCode: "VDCT"), id: 1)
        let status = RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey), hotKeyID,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        if status == noErr {
            log("Hotkey registered: ⌥Space")
        } else {
            logError("RegisterEventHotKey failed: \(status)")
        }
    }
}
