import AppKit
import Carbon.HIToolbox
@preconcurrency import ApplicationServices
import Observation
import LumaTranslatorCore

public struct Shortcut: Equatable {
    public let keyCode: UInt16
    public let modifierFlags: NSEvent.ModifierFlags
    public let displayString: String
}

@Observable
public final class ShortcutManager: @unchecked Sendable {
    public enum ShortcutSlot: String, CaseIterable {
        case globalTranslate
        case showHide
        case retranslate

        var settingsKey: String {
            switch self {
            case .globalTranslate: SettingsStore.Keys.globalTranslateShortcut
            case .showHide: SettingsStore.Keys.showHideShortcut
            case .retranslate: SettingsStore.Keys.retranslateShortcut
            }
        }
    }

    public private(set) var isRecording = false
    private var recordingSlot: ShortcutSlot?
    private var recordingMonitor: Any?
    private var shortcuts: [ShortcutSlot: Shortcut] = [:]
    private var handlers: [ShortcutSlot: () -> Void] = [:]
    private let defaults: UserDefaults
    private let globalHotKeyRegistrar: any GlobalHotKeyRegistering

    public convenience init() {
        self.init(
            defaults: .standard,
            globalHotKeyRegistrar: CarbonGlobalHotKeyRegistrar()
        )
    }

    init(
        defaults: UserDefaults,
        globalHotKeyRegistrar: any GlobalHotKeyRegistering
    ) {
        self.defaults = defaults
        self.globalHotKeyRegistrar = globalHotKeyRegistrar

        // Register default shortcut values on first launch
        let registeredDefaults: [String: String] = [
            SettingsStore.Keys.globalTranslateShortcut: SettingsStore.Defaults.globalTranslateShortcut,
            SettingsStore.Keys.showHideShortcut: SettingsStore.Defaults.showHideShortcut,
            SettingsStore.Keys.retranslateShortcut: SettingsStore.Defaults.retranslateShortcut,
        ]
        defaults.register(defaults: registeredDefaults)

        for slot in ShortcutSlot.allCases {
            let display = defaults.string(forKey: slot.settingsKey) ?? ""
            if !display.isEmpty, let shortcut = Self.parseShortcut(from: display) {
                shortcuts[slot] = shortcut
            }
        }
    }

    public func shortcut(for slot: ShortcutSlot) -> Shortcut? {
        shortcuts[slot]
    }

    public func isRecordingSlot(_ slot: ShortcutSlot) -> Bool {
        recordingSlot == slot
    }

    public func setHandler(for slot: ShortcutSlot, action: @escaping () -> Void) {
        handlers[slot] = action
    }

    public func startRecording(for slot: ShortcutSlot) {
        guard !isRecording else { return }
        isRecording = true
        recordingSlot = slot

        recordingMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 {  // Escape
                self.cancelRecording()
                return nil
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let shortcut = Shortcut(
                keyCode: event.keyCode,
                modifierFlags: flags,
                displayString: Self.formatShortcutString(keyCode: event.keyCode, flags: flags)
            )
            self.finishRecording(with: shortcut)
            return nil
        }
    }

    public func cancelRecording() {
        cleanupRecordingMonitor()
        isRecording = false
        recordingSlot = nil
    }

    public func activateGlobalMonitors() {
        deactivateGlobalMonitors()
        let registrations = shortcuts.map { slot, shortcut in
            GlobalHotKeyRegistration(
                keyCode: shortcut.keyCode,
                modifierFlags: shortcut.modifierFlags,
                handler: { [weak self] in
                    self?.handlers[slot]?()
                }
            )
        }
        globalHotKeyRegistrar.register(registrations)
    }

    public func deactivateGlobalMonitors() {
        globalHotKeyRegistrar.removeAll()
    }

    public static func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    public static func promptAccessibility() {
        nonisolated(unsafe) let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        let options = [promptKey: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    static func formatShortcutString(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> String {
        var parts = ""
        if flags.contains(.control) { parts += "\u{2303}" }
        if flags.contains(.option) { parts += "\u{2325}" }
        if flags.contains(.shift) { parts += "\u{21E7}" }
        if flags.contains(.command) { parts += "\u{2318}" }
        parts += " " + Self.keyName(for: keyCode)
        return parts
    }

    private func finishRecording(with shortcut: Shortcut) {
        guard let slot = recordingSlot else { return }
        shortcuts[slot] = shortcut
        defaults.set(shortcut.displayString, forKey: slot.settingsKey)
        cleanupRecordingMonitor()
        isRecording = false
        recordingSlot = nil
        activateGlobalMonitors()
    }

    private func cleanupRecordingMonitor() {
        if let monitor = recordingMonitor {
            NSEvent.removeMonitor(monitor)
            recordingMonitor = nil
        }
    }

    private static func parseShortcut(from displayString: String) -> Shortcut? {
        var remaining = displayString
        var flags: NSEvent.ModifierFlags = []
        while !remaining.isEmpty {
            let char = remaining.first!
            switch char {
            case "\u{2303}": flags.insert(.control)
            case "\u{2325}": flags.insert(.option)
            case "\u{21E7}": flags.insert(.shift)
            case "\u{2318}": flags.insert(.command)
            default: break
            }
            if !"\u{2303}\u{2325}\u{21E7}\u{2318}".contains(char) { break }
            remaining = String(remaining.dropFirst())
        }
        let keyName = remaining.trimmingCharacters(in: .whitespaces)
        guard let keyCode = Self.keyCode(for: keyName) else { return nil }
        return Shortcut(keyCode: keyCode, modifierFlags: flags, displayString: displayString)
    }

    private static func keyName(for keyCode: UInt16) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Delete: return "Delete"
        case kVK_Escape: return "Escape"
        case kVK_ForwardDelete: return "\u{2326}"
        case kVK_Home: return "Home"
        case kVK_End: return "End"
        case kVK_PageUp: return "PageUp"
        case kVK_PageDown: return "PageDown"
        case kVK_UpArrow: return "\u{2191}"
        case kVK_DownArrow: return "\u{2193}"
        case kVK_LeftArrow: return "\u{2190}"
        case kVK_RightArrow: return "\u{2192}"
        default:
            let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
            let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
            guard let data = layoutData else { return "Key(\(keyCode))" }
            let layout = unsafeBitCast(data, to: CFData.self) as Data
            return layout.withUnsafeBytes { ptr -> String in
                guard let basePtr = ptr.baseAddress else { return "Key(\(keyCode))" }
                let layoutPtr = basePtr.assumingMemoryBound(to: UCKeyboardLayout.self)
                var deadKeyState: UInt32 = 0
                var length: Int = 0
                var chars = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layoutPtr, UInt16(keyCode), UInt16(kUCKeyActionDisplay),
                    0, UInt32(LMGetKbdType()), UInt32(kUCKeyTranslateNoDeadKeysBit),
                    &deadKeyState, 4, &length, &chars
                )
                guard status == noErr, length > 0 else { return "Key(\(keyCode))" }
                return String(utf16CodeUnits: chars, count: length).uppercased()
            }
        }
    }

    private static func keyCode(for name: String) -> UInt16? {
        let map: [String: UInt16] = [
            "Space": 49, "Return": 36, "Tab": 48, "Delete": 51, "Escape": 53,
            "\u{2326}": 117, "Home": 115, "End": 119, "PageUp": 116, "PageDown": 121,
            "\u{2191}": 126, "\u{2193}": 125, "\u{2190}": 123, "\u{2192}": 124,
        ]
        if let code = map[name] { return code }
        guard name.count == 1 else { return nil }
        let char = Character(name.uppercased())
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        guard let data = layoutData else {
            return Self.ansiKeyCode(for: char)
        }
        let layout = unsafeBitCast(data, to: CFData.self) as Data
        let layoutKeyCode = layout.withUnsafeBytes { ptr -> UInt16? in
            guard let basePtr = ptr.baseAddress else { return nil }
            let layoutPtr = basePtr.assumingMemoryBound(to: UCKeyboardLayout.self)
            for keyCode: UInt16 in 0..<128 {
                var deadKeyState: UInt32 = 0
                var length: Int = 0
                var chars = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(
                    layoutPtr, keyCode, UInt16(kUCKeyActionDisplay),
                    0, UInt32(LMGetKbdType()), UInt32(kUCKeyTranslateNoDeadKeysBit),
                    &deadKeyState, 4, &length, &chars
                )
                if length > 0 {
                    let result = String(utf16CodeUnits: chars, count: length).uppercased()
                    if result == String(char) { return keyCode }
                }
            }
            return nil
        }
        return layoutKeyCode ?? Self.ansiKeyCode(for: char)
    }

    private static func ansiKeyCode(for character: Character) -> UInt16? {
        let keyCodes: [Character: UInt16] = [
            "A": UInt16(kVK_ANSI_A),
            "B": UInt16(kVK_ANSI_B),
            "C": UInt16(kVK_ANSI_C),
            "D": UInt16(kVK_ANSI_D),
            "E": UInt16(kVK_ANSI_E),
            "F": UInt16(kVK_ANSI_F),
            "G": UInt16(kVK_ANSI_G),
            "H": UInt16(kVK_ANSI_H),
            "I": UInt16(kVK_ANSI_I),
            "J": UInt16(kVK_ANSI_J),
            "K": UInt16(kVK_ANSI_K),
            "L": UInt16(kVK_ANSI_L),
            "M": UInt16(kVK_ANSI_M),
            "N": UInt16(kVK_ANSI_N),
            "O": UInt16(kVK_ANSI_O),
            "P": UInt16(kVK_ANSI_P),
            "Q": UInt16(kVK_ANSI_Q),
            "R": UInt16(kVK_ANSI_R),
            "S": UInt16(kVK_ANSI_S),
            "T": UInt16(kVK_ANSI_T),
            "U": UInt16(kVK_ANSI_U),
            "V": UInt16(kVK_ANSI_V),
            "W": UInt16(kVK_ANSI_W),
            "X": UInt16(kVK_ANSI_X),
            "Y": UInt16(kVK_ANSI_Y),
            "Z": UInt16(kVK_ANSI_Z),
            "0": UInt16(kVK_ANSI_0),
            "1": UInt16(kVK_ANSI_1),
            "2": UInt16(kVK_ANSI_2),
            "3": UInt16(kVK_ANSI_3),
            "4": UInt16(kVK_ANSI_4),
            "5": UInt16(kVK_ANSI_5),
            "6": UInt16(kVK_ANSI_6),
            "7": UInt16(kVK_ANSI_7),
            "8": UInt16(kVK_ANSI_8),
            "9": UInt16(kVK_ANSI_9),
        ]
        return keyCodes[character]
    }
}
