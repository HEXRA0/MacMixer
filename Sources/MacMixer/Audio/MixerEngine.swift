import AudioToolbox
import CoreAudio
import AppKit
import Foundation
import os

/// Central audio mixer engine that manages all application taps and output routing.
@available(macOS 14.2, *)
@MainActor
public final class MixerEngine: ObservableObject {
    public static let shared = MixerEngine()
    private static let logger = Logger(subsystem: "dev.macmixer.app", category: "MixerEngine")

    @Published public private(set) var applications: [AudioApplication] = []
    @Published public private(set) var masterVolume: Float = 1.0
    @Published public private(set) var currentDevice: AudioDeviceManager.DeviceInfo?

    private var taps: [String: ProcessTap] = [:]
    private var processListListenerBlock: AudioObjectPropertyListenerBlock?
    private var scanTimer: Timer?

    private init() {
        self.currentDevice = AudioDeviceManager.shared.currentDevice
        self.masterVolume = AudioDeviceManager.shared.masterVolume()

        setupDeviceCallbacks()
        setupProcessListener()
        scanAudioProcesses()

        // Scan every 1.0 second to catch new audio streams and active playing state
        self.scanTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scanAudioProcesses()
            }
        }
    }

    private func setupDeviceCallbacks() {
        AudioDeviceManager.shared.onDeviceChanged = { [weak self] dev in
            Task { @MainActor in
                self?.currentDevice = dev
                self?.masterVolume = AudioDeviceManager.shared.masterVolume()
                self?.handleOutputDeviceChanged(newUID: dev.uid)
            }
        }

        AudioDeviceManager.shared.onVolumeChanged = { [weak self] vol in
            Task { @MainActor in
                self?.masterVolume = vol
            }
        }
    }

    /// Adjusts the volume of the currently playing app, or falls back to master volume.
    public func adjustActiveAppOrMasterVolume(by delta: Float) {
        if let playingApp = applications.first(where: { $0.isPlaying }) {
            let newVol = max(0.0, min(1.0, playingApp.volume + delta))
            setVolume(newVol, for: playingApp.id)
        } else {
            let newVol = max(0.0, min(1.0, masterVolume + delta))
            setMasterVolume(newVol)
        }
    }

    private func setupProcessListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in
                self?.scanAudioProcesses()
            }
        }
        self.processListListenerBlock = block

        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.global(qos: .userInitiated),
            block
        )
    }

    /// Scans CoreAudio for processes and groups them strictly by user GUI applications.
    public func scanAudioProcesses() {
        let objectIDs = AudioHardwareUtils.getAudioProcessObjectIDs()
        var groupedApps: [String: (app: NSRunningApplication, pids: Set<pid_t>, objectIDs: [AudioObjectID], isPlaying: Bool)] = [:]

        for objID in objectIDs {
            guard let pid = AudioHardwareUtils.getPID(for: objID), pid > 0 else { continue }
            // Filter strictly for real user GUI applications (resolving parent PIDs for Chrome/Electron helpers)
            guard let (userApp, rootBundle) = ProcessHelper.resolveUserApp(pid: pid) else {
                continue
            }

            let isPlaying = AudioHardwareUtils.isProcessRunningAudio(processObjectID: objID)

            if var existing = groupedApps[rootBundle] {
                existing.pids.insert(pid)
                if !existing.objectIDs.contains(objID) {
                    existing.objectIDs.append(objID)
                }
                existing.isPlaying = existing.isPlaying || isPlaying
                groupedApps[rootBundle] = existing
            } else {
                groupedApps[rootBundle] = (
                    app: userApp,
                    pids: [pid],
                    objectIDs: [objID],
                    isPlaying: isPlaying
                )
            }
        }

        var newAppList: [AudioApplication] = []

        for (bundleID, info) in groupedApps {
            let savedVol = VolumeStore.shared.savedVolume(for: bundleID) ?? 1.0
            let savedMute = VolumeStore.shared.savedMute(for: bundleID)
            let appName = info.app.localizedName ?? bundleID
            let icon = ProcessHelper.appIcon(for: info.app)

            let app = AudioApplication(
                id: bundleID,
                name: appName,
                bundleIdentifier: bundleID,
                pids: info.pids,
                audioObjectIDs: info.objectIDs,
                icon: icon,
                volume: savedVol,
                isMuted: savedMute,
                isPlaying: info.isPlaying,
                isSystemApp: false
            )
            newAppList.append(app)

            syncTapForApp(app)
        }

        // Apps that quit must release their tap and aggregate device, or they keep running.
        for id in Array(taps.keys) where groupedApps[id] == nil {
            taps.removeValue(forKey: id)?.deactivate()
        }

        // The volume keys and Control Center change the master volume behind our back.
        let systemVolume = AudioDeviceManager.shared.masterVolume()
        if abs(systemVolume - masterVolume) > 0.001 {
            masterVolume = systemVolume
        }

        // Sort: Playing applications first, then alphabetically
        newAppList.sort {
            if $0.isPlaying != $1.isPlaying {
                return $0.isPlaying && !$1.isPlaying
            }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }

        self.applications = newAppList
    }

    private func syncTapForApp(_ app: AudioApplication) {
        guard let outputUID = AudioDeviceManager.shared.currentDevice?.uid else { return }

        if let existingTap = taps[app.id] {
            existingTap.updateProcessObjects(app.audioObjectIDs, outputUID: outputUID)
            existingTap.volume = app.volume
            existingTap.isMuted = app.isMuted

            if (app.volume < 1.0 || app.isMuted) && !existingTap.isActive {
                existingTap.activate(outputUID: outputUID)
            } else if app.volume >= 1.0 && !app.isMuted && existingTap.isActive {
                existingTap.deactivate()
            }
            return
        }

        if app.volume < 1.0 || app.isMuted {
            let newTap = ProcessTap(
                appIdentifier: app.id,
                processObjectIDs: app.audioObjectIDs,
                volume: app.volume,
                isMuted: app.isMuted
            )
            taps[app.id] = newTap
            newTap.activate(outputUID: outputUID)
        }
    }

    public func setVolume(_ volume: Float, for appID: String) {
        guard let index = applications.firstIndex(where: { $0.id == appID }) else { return }
        var app = applications[index]
        app.volume = volume
        applications[index] = app

        VolumeStore.shared.saveVolume(volume, for: appID)

        guard let outputUID = AudioDeviceManager.shared.currentDevice?.uid else { return }

        if let tap = taps[appID] {
            tap.volume = volume
            if (volume < 1.0 || app.isMuted) && !tap.isActive {
                tap.activate(outputUID: outputUID)
            } else if volume >= 1.0 && !app.isMuted && tap.isActive {
                tap.deactivate()
            }
        } else if volume < 1.0 || app.isMuted {
            let newTap = ProcessTap(
                appIdentifier: appID,
                processObjectIDs: app.audioObjectIDs,
                volume: volume,
                isMuted: app.isMuted
            )
            taps[appID] = newTap
            newTap.activate(outputUID: outputUID)
        }
    }

    public func setMuted(_ isMuted: Bool, for appID: String) {
        guard let index = applications.firstIndex(where: { $0.id == appID }) else { return }
        var app = applications[index]
        app.isMuted = isMuted
        applications[index] = app

        VolumeStore.shared.saveMute(isMuted, for: appID)

        guard let outputUID = AudioDeviceManager.shared.currentDevice?.uid else { return }

        if let tap = taps[appID] {
            tap.isMuted = isMuted
            if (isMuted || app.volume < 1.0) && !tap.isActive {
                tap.activate(outputUID: outputUID)
            } else if !isMuted && app.volume >= 1.0 && tap.isActive {
                tap.deactivate()
            }
        } else if isMuted || app.volume < 1.0 {
            let newTap = ProcessTap(
                appIdentifier: appID,
                processObjectIDs: app.audioObjectIDs,
                volume: app.volume,
                isMuted: isMuted
            )
            taps[appID] = newTap
            newTap.activate(outputUID: outputUID)
        }
    }

    public func setMasterVolume(_ volume: Float) {
        masterVolume = volume
        AudioDeviceManager.shared.setMasterVolume(volume)
    }

    private func handleOutputDeviceChanged(newUID: String) {
        Self.logger.info("Output device changed to UID: \(newUID), re-routing active taps...")
        for (_, tap) in taps where tap.isActive {
            tap.deactivate()
            tap.activate(outputUID: newUID)
        }
    }

    deinit {
        scanTimer?.invalidate()
        for (_, tap) in taps {
            tap.deactivate()
        }
    }
}
