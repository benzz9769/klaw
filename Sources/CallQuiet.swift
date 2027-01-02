import Foundation
import AudioToolbox
import CoreAudio

/// Detects phone and voice calls without microphone permission.
///
/// Signals, in order:
/// 1. Any CoreAudio process other than Klaw that is running input.
/// 2. A dedicated call app (FaceTime, Phone, Continuity telephony) that is running audio,
///    which also covers an incoming ring before the microphone opens.
/// 3. Any input device reporting `kAudioDevicePropertyDeviceIsRunningSomewhere`.
///
/// Klaw itself only plays output, so its own clicks cannot satisfy (1) or (3).
enum CallQuietDetector {
    private static let callBundleIDs: Set<String> = [
        "com.apple.FaceTime",
        "com.apple.TelephonyUtilities",
        "com.apple.CallHistory",
        "com.apple.mobilephone",
        "com.apple.Phone",
        "com.apple.avconferenced"
    ]

    static func isCallActive() -> Bool {
        if otherProcessIsCapturingInput() { return true }
        if dedicatedCallAppIsRunningAudio() { return true }
        if anyInputDeviceIsRunningSomewhere() { return true }
        return false
    }

    private static func otherProcessIsCapturingInput() -> Bool {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        for process in audioProcesses() {
            if process.pid == selfPID { continue }
            if process.runningInput { return true }
        }
        return false
    }

    private static func dedicatedCallAppIsRunningAudio() -> Bool {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        for process in audioProcesses() {
            if process.pid == selfPID { continue }
            guard let bundle = process.bundleID, callBundleIDs.contains(bundle) else { continue }
            if process.runningInput || process.runningOutput || process.running { return true }
        }
        return false
    }

    private static func anyInputDeviceIsRunningSomewhere() -> Bool {
        for device in audioDevices() where deviceHasInput(device) {
            if deviceIsRunningSomewhere(device) { return true }
        }
        // Fallback: default input, matching the original v3 check.
        if let device = defaultInputDevice(), deviceIsRunningSomewhere(device) { return true }
        return false
    }

    // MARK: - CoreAudio helpers

    private struct AudioProcessInfo {
        var pid: pid_t
        var bundleID: String?
        var running: Bool
        var runningInput: Bool
        var runningOutput: Bool
    }

    private static func audioProcesses() -> [AudioProcessInfo] {
        // 'prs#' — available on macOS 14.4+. If the selector is missing, return empty
        // and let the device-level check handle detection.
        let selector = AudioObjectPropertySelector(0x70727323)
        var addr = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var ids = [AudioObjectID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &ids) == noErr else { return [] }

        var result: [AudioProcessInfo] = []
        for id in ids {
            let pid = intProperty(id, selector: 0x70706964) ?? -1 // 'ppid'
            let bundle = stringProperty(id, selector: 0x70626964) // 'pbid'
            let running = boolProperty(id, selector: 0x7069723F) // 'pir?'
            let input = boolProperty(id, selector: 0x70697269) // 'piri'
            let output = boolProperty(id, selector: 0x7069726F) // 'piro'
            result.append(AudioProcessInfo(pid: pid_t(pid), bundleID: bundle, running: running, runningInput: input, runningOutput: output))
        }
        return result
    }

    private static func audioDevices() -> [AudioObjectID] {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var ids = [AudioObjectID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    private static func defaultInputDevice() -> AudioObjectID? {
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID)
        guard status == noErr, deviceID != kAudioObjectUnknown else { return nil }
        return deviceID
    }

    private static func deviceHasInput(_ device: AudioObjectID) -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &addr, 0, nil, &size) == noErr, size > 0 else { return false }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, raw) == noErr else { return false }
        let list = raw.assumingMemoryBound(to: AudioBufferList.self)
        let buffers = UnsafeMutableAudioBufferListPointer(list)
        return buffers.contains { $0.mNumberChannels > 0 }
    }

    private static func deviceIsRunningSomewhere(_ device: AudioObjectID) -> Bool {
        var running: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &running)
        return status == noErr && running != 0
    }

    private static func boolProperty(_ object: AudioObjectID, selector: AudioObjectPropertySelector) -> Bool {
        (intProperty(object, selector: selector) ?? 0) != 0
    }

    private static func intProperty(_ object: AudioObjectID, selector: AudioObjectPropertySelector) -> Int32? {
        var addr = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Int32 = 0
        var size = UInt32(MemoryLayout<Int32>.size)
        // PID is pid_t / Int32; running flags are UInt32. Try UInt32 first, then Int32.
        var wide: UInt32 = 0
        var wideSize = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectGetPropertyData(object, &addr, 0, nil, &wideSize, &wide) == noErr {
            return Int32(bitPattern: wide)
        }
        guard AudioObjectGetPropertyData(object, &addr, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func stringProperty(_ object: AudioObjectID, selector: AudioObjectPropertySelector) -> String? {
        var addr = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size = UInt32(MemoryLayout<CFString?>.size)
        var value: Unmanaged<CFString>?
        let status = withUnsafeMutablePointer(to: &value) { ptr -> OSStatus in
            AudioObjectGetPropertyData(object, &addr, 0, nil, &size, ptr)
        }
        guard status == noErr, let cf = value?.takeRetainedValue() else { return nil }
        return cf as String
    }
}
