import XCTest
@testable import LumaTranslatorCore

final class TranslationRequestTests: XCTestCase {
    func testRequestKeepsExistingInitializerSourceCompatible() {
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )

        XCTAssertEqual(request.text, "Hello")
        XCTAssertEqual(request.sourceLanguage, "English")
        XCTAssertEqual(request.targetLanguage, "Chinese")
        XCTAssertNil(request.secondaryTargetLanguage)
        XCTAssertNil(request.modelName)
        XCTAssertNil(request.preserveTerms)
        XCTAssertNil(request.systemPrompt)
        XCTAssertNil(request.endpoint)
    }

    func testRequestStoresFrozenExecutionContext() {
        let endpoint = ModelEndpoint(
            displayName: "Frozen",
            providerKind: .anthropic,
            baseURL: "https://frozen.example/v1",
            defaultModel: "frozen-model",
            allowsEmptyAPIKey: true
        )
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese",
            systemPrompt: "Frozen prompt",
            endpoint: endpoint
        )

        XCTAssertEqual(request.systemPrompt, "Frozen prompt")
        XCTAssertEqual(request.endpoint, endpoint)
    }

    func testRequestCanCaptureModelSettingsForSameSessionRetry() {
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese",
            modelName: "gpt-4.1-mini",
            preserveTerms: true
        )

        XCTAssertEqual(request.modelName, "gpt-4.1-mini")
        XCTAssertEqual(request.preserveTerms, true)
    }

    func testRequestStoresSecondaryTargetLanguage() {
        let request = TranslationRequest(
            text: "你好",
            sourceLanguage: "Chinese",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            modelName: "gpt-test",
            preserveTerms: false
        )

        XCTAssertEqual(request.text, "你好")
        XCTAssertEqual(request.sourceLanguage, "Chinese")
        XCTAssertEqual(request.targetLanguage, "Chinese")
        XCTAssertEqual(request.secondaryTargetLanguage, "English")
        XCTAssertEqual(request.modelName, "gpt-test")
        XCTAssertEqual(request.preserveTerms, false)
    }
}
