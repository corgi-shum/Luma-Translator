import XCTest
import AppKit
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class ShortcutManagerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "ShortcutManagerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testShortcutDisplayStringFormatting() {
        let shortcut = Shortcut(
            keyCode: 49,
            modifierFlags: .option,
            displayString: "\u{2325} Space"
        )
        XCTAssertEqual(shortcut.displayString, "\u{2325} Space")
        XCTAssertEqual(shortcut.keyCode, 49)
        XCTAssertTrue(shortcut.modifierFlags.contains(.option))
    }

    func testShortcutEquality() {
        let a = Shortcut(keyCode: 49, modifierFlags: .option, displayString: "\u{2325} Space")
        let b = Shortcut(keyCode: 49, modifierFlags: .option, displayString: "\u{2325} Space")
        let c = Shortcut(keyCode: 36, modifierFlags: .command, displayString: "\u{2318} Return")
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testShortcutSlotRawValues() {
        XCTAssertEqual(ShortcutManager.ShortcutSlot.globalTranslate.rawValue, "globalTranslate")
        XCTAssertEqual(ShortcutManager.ShortcutSlot.showHide.rawValue, "showHide")
        XCTAssertEqual(ShortcutManager.ShortcutSlot.retranslate.rawValue, "retranslate")
    }

    func testFormatShortcutString() {
        XCTAssertEqual(
            ShortcutManager.formatShortcutString(keyCode: 49, flags: .option),
            "\u{2325} Space"
        )
        XCTAssertEqual(
            ShortcutManager.formatShortcutString(keyCode: 49, flags: [.command, .shift]),
            "\u{21E7}\u{2318} Space"
        )
    }

    func testActivateGlobalMonitorsRegistersConfiguredShortcutsWithCarbonRegistrar() {
        let registrar = RecordingGlobalHotKeyRegistrar()
        let manager = ShortcutManager(defaults: defaults, globalHotKeyRegistrar: registrar)

        manager.activateGlobalMonitors()

        XCTAssertEqual(registrar.registrations.map(\.keyCode).sorted(), [15, 17, 49])
        XCTAssertEqual(registrar.registrations.map(\.modifierFlags), [.option, .option, .option])
    }

    func testRegisteredCarbonHotKeyInvokesMatchingHandler() {
        let registrar = RecordingGlobalHotKeyRegistrar()
        let manager = ShortcutManager(defaults: defaults, globalHotKeyRegistrar: registrar)
        var invocationCount = 0
        manager.setHandler(for: .globalTranslate) {
            invocationCount += 1
        }

        manager.activateGlobalMonitors()
        registrar.invoke(keyCode: 49, modifierFlags: .option)

        XCTAssertEqual(invocationCount, 1)
    }

    func testDeactivateGlobalMonitorsRemovesCarbonRegistrations() {
        let registrar = RecordingGlobalHotKeyRegistrar()
        let manager = ShortcutManager(defaults: defaults, globalHotKeyRegistrar: registrar)
        manager.activateGlobalMonitors()

        manager.deactivateGlobalMonitors()

        XCTAssertEqual(registrar.removeAllCallCount, 2)
        XCTAssertTrue(registrar.registrations.isEmpty)
    }
}

private final class RecordingGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
    private(set) var registrations: [GlobalHotKeyRegistration] = []
    private(set) var removeAllCallCount = 0

    func register(_ registrations: [GlobalHotKeyRegistration]) {
        self.registrations = registrations
    }

    func removeAll() {
        removeAllCallCount += 1
        registrations = []
    }

    func invoke(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags) {
        registrations.first {
            $0.keyCode == keyCode && $0.modifierFlags == modifierFlags
        }?.handler()
    }
}
