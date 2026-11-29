import ArightCore
import CoreAudio
import Foundation

/// The Mac's sound outputs, through CoreAudio's public properties.
public struct SystemSound: SoundSwitching {
    public init() {}

    public func outputs() -> [SoundOutput] {
        devices().filter(plays).compactMap { device in
            guard let uid = text(device, kAudioDevicePropertyDeviceUID),
                let name = text(device, kAudioObjectPropertyName)
            else { return nil }
            return SoundOutput(uid: uid, name: name)
        }
    }

    public func current() -> String? {
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(Self.system, &address, 0, nil, &size, &device)
        guard status == noErr else { return nil }
        return text(device, kAudioDevicePropertyDeviceUID)
    }

    public func choose(_ uid: String) -> Bool {
        guard var device = devices().first(where: { text($0, kAudioDevicePropertyDeviceUID) == uid }) else {
            return false
        }
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectSetPropertyData(Self.system, &address, 0, nil, size, &device) == noErr
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(
        _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private func devices() -> [AudioDeviceID] {
        var address = Self.address(kAudioHardwarePropertyDevices)
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(Self.system, &address, 0, nil, &size) == noErr else { return [] }
        var found = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(Self.system, &address, 0, nil, &size, &found) == noErr else { return [] }
        return found
    }

    /// Whether sound can be sent to it.
    private func plays(_ device: AudioDeviceID) -> Bool {
        var address = Self.address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput)
        var size = UInt32(0)
        return AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr && size > 0
    }

    private func text(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = Self.address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0)
        }
        guard status == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}
