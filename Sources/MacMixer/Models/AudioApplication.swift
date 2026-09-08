import AppKit
import CoreAudio
import Foundation

/// Represents a running user application that has audio capabilities.
public struct AudioApplication: Identifiable, Hashable {
    public let id: String
    public let name: String
    public let bundleIdentifier: String?
    public var pids: Set<pid_t>
    public var audioObjectIDs: [AudioObjectID]
    public var icon: NSImage
    public var volume: Float
    public var isMuted: Bool
    public var isPlaying: Bool
    public var isSystemApp: Bool

    public init(
        id: String,
        name: String,
        bundleIdentifier: String?,
        pids: Set<pid_t>,
        audioObjectIDs: [AudioObjectID],
        icon: NSImage,
        volume: Float = 1.0,
        isMuted: Bool = false,
        isPlaying: Bool = false,
        isSystemApp: Bool = false
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.pids = pids
        self.audioObjectIDs = audioObjectIDs
        self.icon = icon
        self.volume = volume
        self.isMuted = isMuted
        self.isPlaying = isPlaying
        self.isSystemApp = isSystemApp
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    public static func == (lhs: AudioApplication, rhs: AudioApplication) -> Bool {
        lhs.id == rhs.id
    }
}
