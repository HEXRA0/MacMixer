import AudioToolbox
import CoreAudio
import Foundation
import os

/// Manages the Core Audio process tap, aggregate device, and real-time audio gain scaling
/// for a target application (including all associated helper/AudioService processes).
@available(macOS 14.2, *)
public final class ProcessTap: @unchecked Sendable {
    private static let logger = Logger(subsystem: "dev.macmixer.app", category: "ProcessTap")

    public let appIdentifier: String
    public private(set) var processObjectIDs: [AudioObjectID]

    // Thread-safe values read by the real-time audio IO render thread
    private nonisolated(unsafe) var _volume: Float = 1.0
    private nonisolated(unsafe) var _isMuted: Bool = false
    private nonisolated(unsafe) var _currentGain: Float = 1.0
    private nonisolated(unsafe) var _rampFactor: Float = 0.01

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?

    public private(set) var isActive: Bool = false
    private var activeOutputUID: String?

    public var volume: Float {
        get { _volume }
        set {
            _volume = max(0.0, min(1.0, newValue))
        }
    }

    public var isMuted: Bool {
        get { _isMuted }
        set { _isMuted = newValue }
    }

    public init(
        appIdentifier: String,
        processObjectIDs: [AudioObjectID],
        volume: Float = 1.0,
        isMuted: Bool = false
    ) {
        self.appIdentifier = appIdentifier
        self.processObjectIDs = processObjectIDs
        self._volume = volume
        self._isMuted = isMuted
        self._currentGain = isMuted ? 0.0 : volume
    }

    /// Updates the process object IDs if child helper processes were added/removed.
    public func updateProcessObjects(_ newIDs: [AudioObjectID], outputUID: String) {
        guard Set(newIDs) != Set(processObjectIDs) else { return }
        self.processObjectIDs = newIDs
        if isActive {
            deactivate()
            activate(outputUID: outputUID)
        }
    }

    /// Activates the Core Audio tap and aggregate output device.
    public func activate(outputUID: String) {
        if isActive {
            if activeOutputUID != outputUID {
                deactivate()
            } else {
                return
            }
        }
        guard !processObjectIDs.isEmpty else { return }

        self.activeOutputUID = outputUID
        let tapUUID = UUID()

        // 1. Create CATapDescription with .mutedWhenTapped
        let tapDesc = CATapDescription(stereoMixdownOfProcesses: processObjectIDs)
        tapDesc.uuid = tapUUID
        tapDesc.muteBehavior = .mutedWhenTapped
        tapDesc.isPrivate = true
        tapDesc.name = "MacMixer Tap [\(appIdentifier)]"

        var createdTapID = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(tapDesc, &createdTapID)
        guard tapStatus == noErr, createdTapID != AudioObjectID(kAudioObjectUnknown) else {
            Self.logger.error("Failed to create process tap for \(self.appIdentifier), status: \(tapStatus)")
            return
        }
        self.tapID = createdTapID

        // 2. Create Aggregate Device with separate subdevice (hardware) and tap list
        let aggDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey: "MacMixer Aggregate [\(appIdentifier)]",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceClockDeviceKey: outputUID,
            kAudioAggregateDeviceSubDeviceListKey: [
                [kAudioSubDeviceUIDKey: outputUID, kAudioSubDeviceDriftCompensationKey: false]
            ],
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubDeviceUIDKey: tapUUID.uuidString, kAudioSubDeviceDriftCompensationKey: true]
            ],
            kAudioAggregateDeviceIsPrivateKey: true
        ]

        var createdAggID = AudioObjectID(kAudioObjectUnknown)
        let aggStatus = AudioHardwareCreateAggregateDevice(aggDesc as CFDictionary, &createdAggID)
        guard aggStatus == noErr, createdAggID != AudioObjectID(kAudioObjectUnknown) else {
            Self.logger.error("Failed to create aggregate device for \(self.appIdentifier), status: \(aggStatus)")
            AudioHardwareDestroyProcessTap(createdTapID)
            self.tapID = AudioObjectID(kAudioObjectUnknown)
            return
        }
        self.aggregateID = createdAggID

        // 3. Register IO Proc for real-time buffer scaling
        var createdProcID: AudioDeviceIOProcID?
        let ioStatus = AudioDeviceCreateIOProcIDWithBlock(
            &createdProcID,
            createdAggID,
            nil
        ) { [weak self] inNow, inInputData, inInputTime, outOutputData, inOutputTime in
            guard let self = self else { return }
            self.processAudio(
                inputData: inInputData,
                outputData: outOutputData
            )
        }

        guard ioStatus == noErr, let proc = createdProcID else {
            Self.logger.error("Failed to create IO proc for \(self.appIdentifier), status: \(ioStatus)")
            AudioHardwareDestroyAggregateDevice(createdAggID)
            AudioHardwareDestroyProcessTap(createdTapID)
            self.aggregateID = AudioObjectID(kAudioObjectUnknown)
            self.tapID = AudioObjectID(kAudioObjectUnknown)
            return
        }
        self.procID = proc

        // 4. Start aggregate audio device
        let startStatus = AudioDeviceStart(createdAggID, proc)
        if startStatus == noErr {
            self.isActive = true
            Self.logger.info("Activated tap successfully for \(self.appIdentifier)")
        } else {
            Self.logger.error("Failed to start audio device for \(self.appIdentifier), status: \(startStatus)")
            deactivate()
        }
    }

    /// Deactivates and destroys the tap and aggregate device.
    public func deactivate() {
        guard isActive || aggregateID != AudioObjectID(kAudioObjectUnknown) else { return }

        if let proc = procID, aggregateID != AudioObjectID(kAudioObjectUnknown) {
            AudioDeviceStop(aggregateID, proc)
            AudioDeviceDestroyIOProcID(aggregateID, proc)
            procID = nil
        }

        if aggregateID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = AudioObjectID(kAudioObjectUnknown)
        }

        if tapID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }

        isActive = false
        activeOutputUID = nil
        Self.logger.info("Deactivated tap for \(self.appIdentifier)")
    }

    /// Real-time Core Audio render callback
    private func processAudio(
        inputData: UnsafePointer<AudioBufferList>,
        outputData: UnsafeMutablePointer<AudioBufferList>
    ) {
        let inBuffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
        let outBuffers = UnsafeMutableAudioBufferListPointer(outputData)

        let targetGain: Float = _isMuted ? 0.0 : _volume
        var currentGain = _currentGain
        let ramp = _rampFactor

        for i in 0..<min(inBuffers.count, outBuffers.count) {
            let inBuf = inBuffers[i]
            let outBuf = outBuffers[i]

            guard let inPtr = inBuf.mData, let outPtr = outBuf.mData else { continue }
            let byteCount = min(inBuf.mDataByteSize, outBuf.mDataByteSize)

            if targetGain == 0.0 && currentGain < 0.001 {
                // Completely muted
                memset(outPtr, 0, Int(outBuf.mDataByteSize))
                currentGain = 0.0
                continue
            }

            // Bit-perfect direct passthrough when at 100% volume
            if targetGain >= 0.999 && currentGain >= 0.999 {
                memcpy(outPtr, inPtr, Int(byteCount))
                if outBuf.mDataByteSize > byteCount {
                    memset(outPtr.advanced(by: Int(byteCount)), 0, Int(outBuf.mDataByteSize - byteCount))
                }
                currentGain = 1.0
                continue
            }

            let sampleCount = Int(byteCount) / MemoryLayout<Float32>.size
            let inSamples = inPtr.bindMemory(to: Float32.self, capacity: sampleCount)
            let outSamples = outPtr.bindMemory(to: Float32.self, capacity: sampleCount)

            for s in 0..<sampleCount {
                currentGain += (targetGain - currentGain) * ramp
                outSamples[s] = inSamples[s] * currentGain
            }

            if outBuf.mDataByteSize > byteCount {
                memset(outPtr.advanced(by: Int(byteCount)), 0, Int(outBuf.mDataByteSize - byteCount))
            }
        }

        _currentGain = currentGain
    }

    deinit {
        deactivate()
    }
}
