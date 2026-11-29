import Carbon.HIToolbox

/// Global shortcuts through Carbon, which needs no extra permission. One handler serves them all.
@MainActor
final class HotKeys {
    private struct Key {
        let pressed: @MainActor () -> Void
        let released: (@MainActor () -> Void)?
    }

    private static let signature = OSType(0x4152_4754)
    private static var keys: [UInt32: Key] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?

    func register(
        id: UInt32, keyCode: UInt32, modifiers: UInt32, released: (@MainActor () -> Void)? = nil,
        pressed: @escaping @MainActor () -> Void
    ) -> Bool {
        guard installHandler(), refs[id] == nil else { return false }
        var ref: EventHotKeyRef?
        let hotKey = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKey, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs[id] = ref
        Self.keys[id] = Key(pressed: pressed, released: released)
        return true
    }

    func unregister(id: UInt32) {
        guard let ref = refs.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(ref)
        Self.keys[id] = nil
    }

    private func installHandler() -> Bool {
        if handler != nil { return true }
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var key = EventHotKeyID()
                let read = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &key)
                guard read == noErr else { return read }
                let id = key.id
                let down = GetEventKind(event) == UInt32(kEventHotKeyPressed)
                // Carbon calls this on the main thread; handling it here keeps press and release in order.
                MainActor.assumeIsolated { HotKeys.perform(id, down: down) }
                return noErr
            }, types.count, &types, nil, &handler)
        return status == noErr
    }

    private static func perform(_ id: UInt32, down: Bool) {
        guard let key = keys[id] else { return }
        if down {
            key.pressed()
        } else {
            key.released?()
        }
    }
}
