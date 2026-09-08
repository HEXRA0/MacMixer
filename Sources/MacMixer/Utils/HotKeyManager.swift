import Carbon
import Foundation
import os

/// Manages global keyboard shortcuts across macOS using Carbon RegisterEventHotKey
/// without requiring Accessibility permissions.
public final class HotKeyManager {
    public static let shared = HotKeyManager()
    private static let logger = Logger(subsystem: "dev.macmixer.app", category: "HotKeyManager")

    public var onHotKeyPressed: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?

    private init() {}

    public func register() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            { (handler, event, userData) -> OSStatus in
                DispatchQueue.main.async {
                    HotKeyManager.shared.onHotKeyPressed?()
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            nil
        )

        // Shortcut: Cmd + Shift + M
        let hotKeyID = EventHotKeyID(signature: OSType(1234), id: 1)
        let modifierFlags = UInt32(cmdKey | shiftKey)
        let keyCode = UInt32(kVK_ANSI_M)

        let status = RegisterEventHotKey(
            keyCode,
            modifierFlags,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status == noErr {
            Self.logger.info("Registered global hotkey (Cmd + Shift + M) successfully.")
        } else {
            Self.logger.error("Failed to register global hotkey, status: \(status)")
        }
    }
}
