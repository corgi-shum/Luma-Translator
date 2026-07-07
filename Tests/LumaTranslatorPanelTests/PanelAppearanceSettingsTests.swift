import AppKit
import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorPanel

final class PanelAppearanceSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "PanelAppearanceSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testPanelWidthMapping() {
        XCTAssertEqual(PanelAppearanceSettings.panelWidth(for: "Compact"), 360)
        XCTAssertEqual(PanelAppearanceSettings.panelWidth(for: "Medium"), 420)
        XCTAssertEqual(PanelAppearanceSettings.panelWidth(for: "Wide"), 500)
        XCTAssertEqual(PanelAppearanceSettings.panelWidth(for: "Unexpected"), 420)
    }

    func testCurrentPanelWidthReadsStoredSetting() {
        defaults.set("Wide", forKey: SettingsStore.Keys.appearancePanelWidth)

        XCTAssertEqual(PanelAppearanceSettings.currentPanelWidth(defaults: defaults), 500)
    }

    func testShadowOutsetCreatesWindowSpaceForRoundedShadow() {
        XCTAssertEqual(PanelAppearanceSettings.shadowOutset(for: 0), 0)
        XCTAssertEqual(PanelAppearanceSettings.shadowOutset(for: 1), 28)
        XCTAssertEqual(
            PanelAppearanceSettings.windowWidth(contentWidth: 500, shadowIntensity: 1),
            556
        )
    }

    func testMaterialMapping() {
        XCTAssertEqual(PanelAppearanceSettings.material(for: "Menu"), .menu)
        XCTAssertEqual(PanelAppearanceSettings.material(for: "HUD Window"), .hudWindow)
        XCTAssertEqual(PanelAppearanceSettings.material(for: "Popover"), .popover)
        XCTAssertEqual(PanelAppearanceSettings.material(for: "Sidebar"), .sidebar)
        XCTAssertEqual(PanelAppearanceSettings.material(for: "Unexpected"), .menu)
    }

    func testNumericClamping() {
        XCTAssertEqual(PanelAppearanceSettings.fontSize(-1), 12)
        XCTAssertEqual(PanelAppearanceSettings.fontSize(30), 24)
        XCTAssertEqual(PanelAppearanceSettings.lineSpacing(-1), 0)
        XCTAssertEqual(PanelAppearanceSettings.lineSpacing(20), 12)
        XCTAssertEqual(PanelAppearanceSettings.cornerRadius(2), 8)
        XCTAssertEqual(PanelAppearanceSettings.cornerRadius(40), 28)
        XCTAssertEqual(PanelAppearanceSettings.opacity(-0.5), 0)
        XCTAssertEqual(PanelAppearanceSettings.opacity(1.5), 1)
        XCTAssertEqual(PanelAppearanceSettings.shadowIntensity(-0.5), 0)
        XCTAssertEqual(PanelAppearanceSettings.shadowIntensity(1.5), 1)
    }
}
