import Foundation

/// Persists application volume levels and mute states across restarts.
public final class VolumeStore {
    public static let shared = VolumeStore()

    private let defaults = UserDefaults.standard
    private let volumePrefix = "app_volume_"
    private let mutePrefix = "app_mute_"

    private init() {}

    public func savedVolume(for appIdentifier: String) -> Float? {
        let key = volumePrefix + appIdentifier
        guard defaults.object(forKey: key) != nil else { return nil }
        return defaults.float(forKey: key)
    }

    public func saveVolume(_ volume: Float, for appIdentifier: String) {
        defaults.set(volume, forKey: volumePrefix + appIdentifier)
    }

    public func savedMute(for appIdentifier: String) -> Bool {
        defaults.bool(forKey: mutePrefix + appIdentifier)
    }

    public func saveMute(_ isMuted: Bool, for appIdentifier: String) {
        defaults.set(isMuted, forKey: mutePrefix + appIdentifier)
    }
}
