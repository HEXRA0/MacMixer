import AppKit
import Darwin
import Foundation

public enum ProcessHelper {
    /// Discovers running application metadata for a given process ID.
    public static func runningApp(for pid: pid_t) -> NSRunningApplication? {
        NSRunningApplication(processIdentifier: pid)
    }

    /// Gets parent process ID (PPID) using Darwin libproc.
    public static func getParentPID(pid: pid_t) -> pid_t? {
        var bsdInfo = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        let ret = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, size)
        if ret == size && bsdInfo.pbi_ppid > 1 {
            return pid_t(bsdInfo.pbi_ppid)
        }
        return nil
    }

    /// Normalizes bundle identifier to group helper processes under main application.
    /// E.g. "com.google.Chrome.helper" -> "com.google.Chrome"
    /// "com.apple.WebKit.WebContent" -> "com.apple.Safari"
    public static func rootBundleID(from bundleID: String?) -> String? {
        guard let bundleID = bundleID, !bundleID.isEmpty else { return nil }

        if bundleID.contains("WebKit.WebContent") || bundleID.contains("Safari.SandboxBroker") {
            return "com.apple.Safari"
        }

        let helpers = [".helper", ".Helper", ".Renderer", ".GPU", ".Plugin", ".Service", ".Alerts"]
        var normalized = bundleID
        for suffix in helpers {
            if let range = normalized.range(of: suffix, options: .caseInsensitive) {
                normalized = String(normalized[..<range.lowerBound])
            }
        }
        return normalized
    }

    /// Resolves a regular user-facing GUI application from a PID by checking the process
    /// and searching up its process hierarchy (PPID) to identify parent apps (e.g. Chrome AudioService).
    public static func resolveUserApp(pid: pid_t) -> (app: NSRunningApplication, rootBundleID: String)? {
        var currentPID = pid

        // Check current PID and up to 3 parent levels
        for _ in 0..<3 {
            if let rawApp = runningApp(for: currentPID),
               let rawBundle = rawApp.bundleIdentifier,
               !rawBundle.isEmpty {

                // Ignore MacMixer itself
                if rawBundle == "dev.macmixer.app" || currentPID == ProcessInfo.processInfo.processIdentifier {
                    return nil
                }

                // Filter known system services
                let ignoredBundles = [
                    "com.apple.controlcenter",
                    "com.apple.notificationcenterui",
                    "com.apple.loginwindow",
                    "com.apple.PowerChime",
                    "com.apple.SiriNCService",
                    "com.apple.Siri",
                    "com.apple.accessibility.universalaccessd"
                ]
                if ignoredBundles.contains(rawBundle) {
                    return nil
                }

                let rootBundle = rootBundleID(from: rawBundle) ?? rawBundle

                // Look for running regular GUI application matching rootBundle
                let matchingApps = NSRunningApplication.runningApplications(withBundleIdentifier: rootBundle)
                if let regularApp = matchingApps.first(where: { $0.activationPolicy == .regular }) {
                    return (regularApp, rootBundle)
                }

                if rawApp.activationPolicy == .regular {
                    return (rawApp, rootBundle)
                }
            }

            guard let parentPID = getParentPID(pid: currentPID) else { break }
            currentPID = parentPID
        }

        return nil
    }

    /// Resolves app icon or provides a default macOS application icon.
    public static func appIcon(for app: NSRunningApplication) -> NSImage {
        if let icon = app.icon {
            return icon
        }
        return NSWorkspace.shared.icon(for: .application)
    }
}
