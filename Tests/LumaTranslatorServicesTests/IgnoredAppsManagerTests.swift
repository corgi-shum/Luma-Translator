import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class IgnoredAppsManagerTests: XCTestCase {
    private var sut: IgnoredAppsManager!
    private let testKey = SettingsStore.Keys.ignoredApps

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: testKey)
        sut = IgnoredAppsManager()
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: testKey)
        sut = nil
        super.tearDown()
    }

    func testInitiallyEmpty() {
        XCTAssertTrue(sut.ignoredBundleIDs.isEmpty)
    }

    func testAddBundleID() {
        sut.add(bundleID: "com.apple.Safari")
        XCTAssertEqual(sut.ignoredBundleIDs, ["com.apple.Safari"])
    }

    func testAddDuplicateBundleID() {
        sut.add(bundleID: "com.apple.Safari")
        sut.add(bundleID: "com.apple.Safari")
        XCTAssertEqual(sut.ignoredBundleIDs, ["com.apple.Safari"])
    }

    func testRemoveBundleID() {
        sut.add(bundleID: "com.apple.Safari")
        sut.add(bundleID: "com.apple.Terminal")
        sut.remove(bundleID: "com.apple.Safari")
        XCTAssertEqual(sut.ignoredBundleIDs, ["com.apple.Terminal"])
    }

    func testRemoveNonexistentBundleID() {
        sut.remove(bundleID: "com.nonexistent.app")
        XCTAssertTrue(sut.ignoredBundleIDs.isEmpty)
    }

    func testIsIgnored() {
        sut.add(bundleID: "com.apple.Safari")
        XCTAssertTrue(sut.isIgnored(bundleID: "com.apple.Safari"))
        XCTAssertFalse(sut.isIgnored(bundleID: "com.apple.Terminal"))
    }

    func testPersistenceViaUserDefaults() {
        sut.add(bundleID: "com.apple.Safari")
        let stored = UserDefaults.standard.stringArray(forKey: testKey)
        XCTAssertEqual(stored, ["com.apple.Safari"])
    }
}
