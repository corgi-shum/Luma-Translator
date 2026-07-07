import XCTest
@testable import LumaTranslatorSettings

final class AboutAppMetadataTests: XCTestCase {
    func testUsesDisplayNameBeforeBundleName() {
        let metadata = AboutAppMetadata(infoDictionary: [
            "CFBundleDisplayName": "Luma Display",
            "CFBundleName": "Luma Bundle",
            "CFBundleShortVersionString": "1.2.3",
            "CFBundleVersion": "456",
        ])

        XCTAssertEqual(metadata.displayName, "Luma Display")
        XCTAssertEqual(metadata.version, "1.2.3")
        XCTAssertEqual(metadata.build, "456")
    }

    func testFallsBackToBundleNameWhenDisplayNameIsBlank() {
        let metadata = AboutAppMetadata(infoDictionary: [
            "CFBundleDisplayName": "   ",
            "CFBundleName": "Luma Bundle",
        ])

        XCTAssertEqual(metadata.displayName, "Luma Bundle")
    }

    func testUsesDefaultsWhenMetadataIsMissingOrBlank() {
        let metadata = AboutAppMetadata(infoDictionary: [
            "CFBundleName": "\n\t",
            "CFBundleShortVersionString": " ",
            "CFBundleVersion": "",
        ])

        XCTAssertEqual(metadata.displayName, "Luma Translator")
        XCTAssertEqual(metadata.version, "—")
        XCTAssertEqual(metadata.build, "—")
    }
}
