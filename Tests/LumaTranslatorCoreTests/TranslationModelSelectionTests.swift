import XCTest
@testable import LumaTranslatorCore

final class TranslationModelSelectionTests: XCTestCase {
    func testMenuStateIncludesCurrentModelWhenMissingFromCandidates() {
        let state = TranslationModelMenuState(
            currentModelName: "gpt-4.1",
            candidateModelNames: ["gpt-4.1-mini", "gpt-4o"]
        )

        XCTAssertEqual(state.currentModelName, "gpt-4.1")
        XCTAssertEqual(state.candidateModelNames, ["gpt-4.1", "gpt-4.1-mini", "gpt-4o"])
    }

    func testMenuStateRemovesDuplicatesWhilePreservingOrder() {
        let state = TranslationModelMenuState(
            currentModelName: "gpt-4.1",
            candidateModelNames: ["gpt-4.1-mini", "gpt-4.1", "gpt-4.1-mini", "gpt-4o"]
        )

        XCTAssertEqual(state.candidateModelNames, ["gpt-4.1", "gpt-4.1-mini", "gpt-4o"])
    }

    func testMenuStateFallsBackToDefaultWhenCurrentModelIsBlank() {
        let state = TranslationModelMenuState(
            currentModelName: "   ",
            candidateModelNames: ["gpt-4.1-mini"]
        )

        XCTAssertEqual(state.currentModelName, SettingsStore.Defaults.modelName)
        XCTAssertEqual(state.candidateModelNames, [SettingsStore.Defaults.modelName, "gpt-4.1-mini"])
    }

    func testMenuStateNormalizesFallbackModelName() {
        let paddedFallbackState = TranslationModelMenuState(
            currentModelName: "   ",
            candidateModelNames: ["gpt-4.1-mini"],
            fallbackModelName: " fallback "
        )

        XCTAssertEqual(paddedFallbackState.currentModelName, "fallback")
        XCTAssertEqual(paddedFallbackState.candidateModelNames, ["fallback", "gpt-4.1-mini"])

        let blankFallbackState = TranslationModelMenuState(
            currentModelName: "   ",
            candidateModelNames: ["gpt-4.1-mini"],
            fallbackModelName: "   "
        )

        XCTAssertEqual(blankFallbackState.currentModelName, SettingsStore.Defaults.modelName)
        XCTAssertEqual(blankFallbackState.candidateModelNames, [SettingsStore.Defaults.modelName, "gpt-4.1-mini"])
    }

    func testMenuStateDropsBlankCandidates() {
        let state = TranslationModelMenuState(
            currentModelName: "gpt-4.1",
            candidateModelNames: ["", "  ", "gpt-4.1-mini"]
        )

        XCTAssertEqual(state.candidateModelNames, ["gpt-4.1", "gpt-4.1-mini"])
    }
}
