import Foundation
import ServiceManagement
import os

/// Manages automatic launch at login using macOS 13+ SMAppService.
public final class LaunchAtLoginManager: ObservableObject {
    public static let shared = LaunchAtLoginManager()
    private static let logger = Logger(subsystem: "dev.macmixer.app", category: "LaunchAtLoginManager")

    @Published public var isEnabled: Bool = false

    private init() {
        self.isEnabled = (SMAppService.mainApp.status == .enabled)
    }

    public func toggle() {
        setLaunchAtLogin(!isEnabled)
    }

    public func setLaunchAtLogin(_ enable: Bool) {
        do {
            if enable {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            self.isEnabled = (SMAppService.mainApp.status == .enabled)
        } catch {
            Self.logger.error("Failed to update Launch at Login: \(error.localizedDescription)")
            // Fallback state update
            self.isEnabled = (SMAppService.mainApp.status == .enabled)
        }
    }
}
