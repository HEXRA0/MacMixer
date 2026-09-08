import AppKit
import SwiftUI

@available(macOS 14.2, *)
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var eventMonitor: Any?
    private var scrollMonitor: Any?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon (MenuBar only app)
        NSApp.setActivationPolicy(.accessory)

        // Setup Popover
        let popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 420)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuBarView())
        self.popover = popover

        // Setup Status Item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            let image = NSImage(systemSymbolName: "slider.vertical.3", accessibilityDescription: "MacMixer")?
                .withSymbolConfiguration(config)
            button.image = image
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "MacMixer - Click to open, scroll to adjust volume (Cmd+Shift+M)"
        }

        // Global monitor to close popover when clicked outside
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            if let popover = self?.popover, popover.isShown {
                popover.performClose(nil)
            }
        }

        // Direct scroll on menu bar icon: adjust active app volume or master volume
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self = self, let button = self.statusItem.button, let window = button.window else {
                return event
            }
            let mouseLoc = NSEvent.mouseLocation
            if window.frame.contains(mouseLoc) {
                let scale: Float = event.hasPreciseScrollingDeltas ? 1 / 140 : 1 / 14
                let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
                    ? Float(event.scrollingDeltaX)
                    : Float(event.scrollingDeltaY)

                Task { @MainActor in
                    MixerEngine.shared.adjustActiveAppOrMasterVolume(by: delta * scale)
                }
                return nil
            }
            return event
        }

        // Setup Global Hotkey (Cmd + Shift + M) to toggle popover
        HotKeyManager.shared.onHotKeyPressed = { [weak self] in
            self?.togglePopover(nil)
        }
        HotKeyManager.shared.register()
    }

    @objc public func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            // Trigger refresh before showing
            Task { @MainActor in
                MixerEngine.shared.scanAudioProcesses()
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
