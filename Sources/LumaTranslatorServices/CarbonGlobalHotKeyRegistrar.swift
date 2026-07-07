import AppKit
import Carbon.HIToolbox
import OSLog

struct GlobalHotKeyRegistration {
    let keyCode: UInt16
    let modifierFlags: NSEvent.ModifierFlags
    let handler: () -> Void
}

protocol GlobalHotKeyRegistering: AnyObject {
    func register(_ registrations: [GlobalHotKeyRegistration])
    func removeAll()
}

final class CarbonGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
    private static let signature: OSType = 0x4C55_4D41  // "LUMA"
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.luma-translator.app",
        category: "GlobalHotKeys"
    )

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var handlers: [UInt32: () -> Void] = [:]

    deinit {
        removeAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    func register(_ registrations: [GlobalHotKeyRegistration]) {
        removeAll()
        installEventHandlerIfNeeded()

        for (index, registration) in registrations.enumerated() {
            let identifier = UInt32(index + 1)
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: identifier)
            var hotKeyRef: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(registration.keyCode),
                Self.carbonModifiers(from: registration.modifierFlags),
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            guard status == noErr, let hotKeyRef else {
                Self.logger.error(
                    "Failed to register key code \(registration.keyCode, privacy: .public): OSStatus \(status, privacy: .public)"
                )
                continue
            }
            hotKeyRefs.append(hotKeyRef)
            handlers[identifier] = registration.handler
            Self.logger.info("Registered key code \(registration.keyCode, privacy: .public)")
        }
    }

    func removeAll() {
        for hotKeyRef in hotKeyRefs {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRefs.removeAll()
        handlers.removeAll()
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else {
            return
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.eventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        if status != noErr {
            Self.logger.error("Failed to install hot-key event handler: OSStatus \(status, privacy: .public)")
        }
    }

    private func invokeHandler(identifier: UInt32) {
        Self.logger.info("Triggered hot key \(identifier, privacy: .public)")
        handlers[identifier]?()
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) {
            modifiers |= UInt32(cmdKey)
        }
        if flags.contains(.option) {
            modifiers |= UInt32(optionKey)
        }
        if flags.contains(.control) {
            modifiers |= UInt32(controlKey)
        }
        if flags.contains(.shift) {
            modifiers |= UInt32(shiftKey)
        }
        return modifiers
    }

    private static let eventHandler: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else {
            return OSStatus(eventNotHandledErr)
        }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr else {
            return status
        }

        let registrar = Unmanaged<CarbonGlobalHotKeyRegistrar>.fromOpaque(userData).takeUnretainedValue()
        registrar.invokeHandler(identifier: hotKeyID.id)
        return noErr
    }
}
