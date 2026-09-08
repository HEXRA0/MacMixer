import AudioToolbox
import CoreAudio
import Foundation
import os

public final class AudioDeviceManager: @unchecked Sendable {
    public static let shared = AudioDeviceManager()
    private static let logger = Logger(subsystem: "dev.macmixer.app", category: "AudioDeviceManager")

    public struct DeviceInfo: Equatable, Identifiable, Hashable {
        public let id: AudioObjectID
        public let uid: String
        public let name: String
    }

    public private(set) var currentDevice: DeviceInfo?

    public var onDeviceChanged: ((DeviceInfo) -> Void)?
    public var onVolumeChanged: ((Float) -> Void)?

    private var listenerBlock: AudioObjectPropertyListenerBlock?

    private init() {
        refreshCurrentDevice()
        setupListeners()
    }

    public func refreshCurrentDevice() {
        let defaultID = AudioHardwareUtils.getDefaultOutputDevice()
        guard defaultID != AudioObjectID(kAudioObjectUnknown),
              let uid = AudioHardwareUtils.getDeviceUID(deviceID: defaultID) else {
            currentDevice = nil
            return
        }
        let name = AudioHardwareUtils.getDeviceName(deviceID: defaultID)
        let info = DeviceInfo(id: defaultID, uid: uid, name: name)
        currentDevice = info
    }

    public func masterVolume() -> Float {
        guard let dev = currentDevice else { return 1.0 }
        return AudioHardwareUtils.getMasterVolume(deviceID: dev.id)
    }

    public func setMasterVolume(_ volume: Float) {
        guard let dev = currentDevice else { return }
        AudioHardwareUtils.setMasterVolume(deviceID: dev.id, volume: volume)
        onVolumeChanged?(volume)
    }

    private func setupListeners() {
        // Listen to default output device changes
        var defaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            self.refreshCurrentDevice()
            if let dev = self.currentDevice {
                DispatchQueue.main.async {
                    self.onDeviceChanged?(dev)
                }
            }
        }
        self.listenerBlock = block

        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultAddr,
            DispatchQueue.global(qos: .userInitiated),
            block
        )
    }
}
