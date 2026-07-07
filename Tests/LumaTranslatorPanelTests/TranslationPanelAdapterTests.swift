import AppKit
import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorPanel

private func sessionStream(_ text: String) -> AsyncStream<TranslationStreamEvent> {
    AsyncStream { continuation in
        continuation.yield(.token(text))
        continuation.finish()
    }
}

@MainActor
private final class RecordingSession: TranslationSessionControlling {
    let request: TranslationRequest
    var retryCount = 0
    var targetLanguageChanges: [String] = []
    var modelChanges: [String] = []
    var retryStream = sessionStream("Retry")
    var targetLanguageStream = sessionStream("Language")
    var modelStream: AsyncStream<TranslationStreamEvent>? = sessionStream("Model")

    init(
        request: TranslationRequest = TranslationRequest(
            text: "Original",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )
    ) {
        self.request = request
    }

    func retry() -> AsyncStream<TranslationStreamEvent> {
        retryCount += 1
        return retryStream
    }

    func changeTargetLanguage(to targetLanguage: String) -> AsyncStream<TranslationStreamEvent> {
        targetLanguageChanges.append(targetLanguage)
        return targetLanguageStream
    }

    func changeModel(to modelName: String) -> AsyncStream<TranslationStreamEvent>? {
        modelChanges.append(modelName)
        return modelStream
    }
}

@MainActor
private final class RecordingClipboard: ClipboardWriting {
    private(set) var writes: [String] = []
    func write(_ text: String) { writes.append(text) }
}

private final class MutablePanelPreferences: PanelPreferencesReading, @unchecked Sendable {
    var automaticallyCopyTranslation: Bool
    init(automaticallyCopyTranslation: Bool) {
        self.automaticallyCopyTranslation = automaticallyCopyTranslation
    }
    func panelSnapshot() -> PanelPreferencesSnapshot {
        PanelPreferencesSnapshot(automaticallyCopyTranslation: automaticallyCopyTranslation)
    }
}

private final class RecordingMenuStateProvider: TranslationModelMenuStateProviding {
    private(set) var readCount = 0
    let state: TranslationModelMenuState
    init(state: TranslationModelMenuState) { self.state = state }
    func modelMenuState() -> TranslationModelMenuState {
        readCount += 1
        return state
    }
}

@MainActor
final class TranslationPanelAdapterTests: XCTestCase {
    func testAdapterIsReleasedAfterLastExternalReferenceIsRemoved() {
        weak var weakAdapter: TranslationPanelAdapter?
        autoreleasepool {
            let adapter = makeAdapter()
            weakAdapter = adapter
        }
        XCTAssertNil(weakAdapter)
    }

    func testShowRetainsSessionAndRetryUsesSessionCommand() {
        let adapter = makeAdapter()
        var session: RecordingSession? = RecordingSession()
        weak var retainedSession: RecordingSession?
        retainedSession = session

        show(adapter, session: session!)
        session = nil
        adapter.retranslateForTesting()

        XCTAssertNotNil(retainedSession)
        XCTAssertEqual(retainedSession?.retryCount, 1)
    }

    func testHideClearsSessionSoRetryDoesNothing() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        show(adapter, session: session)

        adapter.hide()
        adapter.retranslateForTesting()

        XCTAssertEqual(session.retryCount, 0)
    }

    func testTargetLanguageActionCallsSessionCommand() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        show(adapter, session: session)

        adapter.changeTargetLanguageForTesting("Japanese")

        XCTAssertEqual(session.targetLanguageChanges, ["Japanese"])
    }

    func testInvalidTargetLanguageDoesNotCallSessionCommand() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        show(adapter, session: session)

        adapter.changeTargetLanguageForTesting("Auto Detect")

        XCTAssertTrue(session.targetLanguageChanges.isEmpty)
    }

    func testTargetLanguageActionPreservesPinnedState() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        show(adapter, session: session)
        adapter.setPinnedForTesting(true)

        adapter.changeTargetLanguageForTesting("English")

        XCTAssertTrue(adapter.isPinnedForTesting)
        XCTAssertEqual(session.targetLanguageChanges, ["English"])
    }

    func testModelActionCallsOnlySessionCommand() {
        let menu = RecordingMenuStateProvider(
            state: TranslationModelMenuState(
                currentModelName: "gpt-4.1",
                candidateModelNames: ["gpt-4.1-mini"]
            )
        )
        let adapter = makeAdapter(modelMenuStateProvider: menu)
        let session = RecordingSession()
        show(adapter, session: session)

        adapter.changeModelForTesting("gpt-4.1-mini")

        XCTAssertEqual(session.modelChanges, ["gpt-4.1-mini"])
        XCTAssertEqual(menu.readCount, 0)
    }

    func testModelNilDoesNotRestartOrClearCurrentSession() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        session.modelStream = nil
        show(adapter, session: session)

        adapter.changeModelForTesting("gpt-4.1")
        adapter.retranslateForTesting()

        XCTAssertEqual(session.modelChanges, ["gpt-4.1"])
        XCTAssertEqual(session.retryCount, 1)
    }

    func testModelActionPreservesPinnedState() {
        let adapter = makeAdapter()
        let session = RecordingSession()
        show(adapter, session: session)
        adapter.setPinnedForTesting(true)

        adapter.changeModelForTesting("gpt-4.1-mini")

        XCTAssertTrue(adapter.isPinnedForTesting)
        XCTAssertEqual(session.modelChanges, ["gpt-4.1-mini"])
    }

    func testActionsWithoutSessionDoNothing() {
        let adapter = makeAdapter()

        adapter.retranslateForTesting()
        adapter.changeTargetLanguageForTesting("Japanese")
        adapter.changeModelForTesting("gpt-4.1-mini")
    }

    func testOpenSettingsInvokesCallbackWithoutClearingSession() {
        var openSettingsCount = 0
        let adapter = makeAdapter { openSettingsCount += 1 }
        let session = RecordingSession()
        show(adapter, session: session)

        adapter.openSettingsForTesting()
        adapter.retranslateForTesting()

        XCTAssertEqual(openSettingsCount, 1)
        XCTAssertEqual(session.retryCount, 1)
    }

    func testAutomaticallyCopiesCompletedTranslationWhenEnabled() {
        let clipboard = RecordingClipboard()
        let adapter = makeAdapter(autoCopy: true, clipboard: clipboard)

        show(adapter, session: RecordingSession(), stream: completedStream("Copied"))
        waitUntil { clipboard.writes == ["Copied"] }

        XCTAssertEqual(clipboard.writes, ["Copied"])
    }

    func testDoesNotCopyEmptyCompletedTranslationWhenEnabled() {
        let clipboard = RecordingClipboard()
        let adapter = makeAdapter(autoCopy: true, clipboard: clipboard)

        show(adapter, session: RecordingSession(), stream: completedStream(""))
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        XCTAssertTrue(clipboard.writes.isEmpty)
    }

    func testStreamCompletionReadsCurrentPanelPreferencesEachTime() {
        let preferences = MutablePanelPreferences(automaticallyCopyTranslation: false)
        let clipboard = RecordingClipboard()
        let adapter = TranslationPanelAdapter(
            panelPreferences: preferences,
            clipboard: clipboard,
            presentsPanel: false
        )

        show(adapter, session: RecordingSession(), stream: completedStream("First"))
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertTrue(clipboard.writes.isEmpty)

        preferences.automaticallyCopyTranslation = true
        show(adapter, session: RecordingSession(), stream: completedStream("Second"))
        waitUntil { clipboard.writes == ["Second"] }
        XCTAssertEqual(clipboard.writes, ["Second"])
    }

    private func makeAdapter(
        autoCopy: Bool = false,
        clipboard: RecordingClipboard = RecordingClipboard(),
        modelMenuStateProvider: (any TranslationModelMenuStateProviding)? = nil,
        onOpenSettings: (() -> Void)? = nil
    ) -> TranslationPanelAdapter {
        TranslationPanelAdapter(
            panelPreferences: MutablePanelPreferences(automaticallyCopyTranslation: autoCopy),
            clipboard: clipboard,
            presentsPanel: false,
            onOpenSettings: onOpenSettings,
            modelSelectionProvider: modelMenuStateProvider
        )
    }

    private func show(
        _ adapter: TranslationPanelAdapter,
        session: RecordingSession,
        stream: AsyncStream<TranslationStreamEvent>? = nil
    ) {
        adapter.showTranslation(
            session: session,
            stream: stream ?? completedStream("Done"),
            anchor: nil
        )
    }

    private func completedStream(_ text: String) -> AsyncStream<TranslationStreamEvent> {
        AsyncStream { continuation in
            continuation.yield(.token(text))
            continuation.finish()
        }
    }

    private func waitUntil(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, !condition() {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
    }
}
