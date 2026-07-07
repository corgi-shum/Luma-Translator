import Testing
@testable import LumaTranslatorServices

@Suite("AppleScriptBrowserTextProvider")
struct AppleScriptBrowserTextProviderTests {
    let provider = AppleScriptBrowserTextProvider()

    @Test("canHandle returns true for Safari")
    func handlesSafari() {
        #expect(provider.canHandle(bundleID: "com.apple.Safari"))
    }

    @Test("canHandle returns true for Chrome")
    func handlesChrome() {
        #expect(provider.canHandle(bundleID: "com.google.Chrome"))
    }

    @Test("canHandle returns true for Edge")
    func handlesEdge() {
        #expect(provider.canHandle(bundleID: "com.microsoft.edgemac"))
    }

    @Test("canHandle returns true for Brave")
    func handlesBrave() {
        #expect(provider.canHandle(bundleID: "com.brave.Browser"))
    }

    @Test("canHandle returns false for non-browser app")
    func ignoresNonBrowser() {
        #expect(!provider.canHandle(bundleID: "com.apple.TextEdit"))
    }

    @Test("canHandle returns false for empty bundle ID")
    func ignoresEmpty() {
        #expect(!provider.canHandle(bundleID: ""))
    }
}
