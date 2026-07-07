import Foundation
import Testing
@testable import LumaSelectionProbeCore

@Suite("PermissionManager")
struct PermissionManagerTests {
    @Test("opens the Accessibility privacy settings URL")
    func opensAccessibilitySettingsURL() {
        var openedURL: URL?
        let result = PermissionManager.openSystemSettings(using: {
            openedURL = $0
            return true
        })

        #expect(result)
        #expect(
            openedURL?.absoluteString == "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        )
    }

    @Test("propagates opener failure")
    func propagatesOpenerFailure() {
        #expect(!PermissionManager.openSystemSettings(using: { _ in false }))
    }
}
