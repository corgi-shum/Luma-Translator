import Testing
@testable import LumaTranslatorCore
@testable import LumaSelectionProbeCore

private struct MockBrowserTextProvider: BrowserTextProvider {
    var mockText: String?
    var handledBundleIDs: Set<String> = ["com.apple.Safari"]

    func canHandle(bundleID: String) -> Bool {
        handledBundleIDs.contains(bundleID)
    }

    func getSelectedText(bundleID: String) async -> String? {
        mockText
    }
}

@Suite("BrowserTextProvider Injection")
struct BrowserTextProviderInjectionTests {
    @Test("SelectionResolver accepts optional BrowserTextProvider")
    func initWithProvider() {
        let provider = MockBrowserTextProvider()
        let resolver = SelectionResolver(browserTextProvider: provider)
        #expect(resolver != nil)
    }

    @Test("SelectionResolver works without BrowserTextProvider")
    func initWithoutProvider() {
        let resolver = SelectionResolver()
        #expect(resolver != nil)
    }
}
