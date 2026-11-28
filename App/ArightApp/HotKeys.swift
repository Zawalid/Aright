import Carbon.HIToolbox

/// Global shortcuts through Carbon, which needs no extra permission. One handler serves them all.
@MainActor
final class HotKeys {
    private static let signature = OSType(0x4152_4754)
    private static var actions: [UInt32: @MainActor () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?

    func register(id: UInt32, keyCode: UInt32, modifiers: UInt32, action: @escaping @MainActor () -> Void) -> Bool {
        guard installHandler() else { return false }
        var ref: EventHotKeyRef?
        let hotKey = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKey, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        Self.actions[id] = action
        return true
    }

    func unregisterAll() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs = []
        Self.actions = [:]
    }

    private func installHandler() -> Bool {
        if handler != nil { return true }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                var pressed = EventHotKeyID()
                let read = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &pressed)
                guard read == noErr else { return read }
                let id = pressed.id
                Task { @MainActor in HotKeys.perform(id) }
                return noErr
            }, 1, &type, nil, &handler)
        return status == noErr
    }

    private static func perform(_ id: UInt32) {
        actions[id]?()
    }
}
