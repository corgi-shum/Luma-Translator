import CoreGraphics
import XCTest
@testable import LumaTranslatorCore
@testable import LumaTranslatorAppCore

@MainActor
final class CaptureWorkflowTests: XCTestCase {
    func testStandardSuccessReturnsCapturedWithoutPrompting() async {
        let success = TextCaptureResult.success(
            text: "Hello",
            sourceAppName: "Notes",
            sourceBundleID: "com.apple.Notes",
            source: "axSelectedText"
        )
        let dependencies = makeDependencies(results: [success])

        let outcome = await dependencies.workflow.capture(targetAppPID: 42, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .captured(success))
        XCTAssertEqual(
            requests,
            [
                TextCaptureRequest(targetAppPID: 42, allowsClipboardFallback: false)
            ])
        XCTAssertEqual(dependencies.prompt.presentationCount, 0)
        XCTAssertEqual(dependencies.preferences.snapshotReadCount, 1)
    }

    func testAccessibilityPermissionFailureReturnsFailedWithoutPrompting() async {
        let dependencies = makeDependencies(results: [
            .failure(
                reason: .accessibilityPermissionMissing,
                sourceAppName: nil,
                sourceBundleID: nil
            )
        ])

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)

        XCTAssertEqual(outcome, .failed(.accessibilityPermissionMissing))
        XCTAssertEqual(dependencies.prompt.presentationCount, 0)
    }

    func testSelectionUnavailableAcceptEnablesPreferenceAndRetriesWithFallback() async {
        let retrySuccess = TextCaptureResult.success(
            text: "Copied",
            sourceAppName: "Preview",
            sourceBundleID: "com.apple.Preview",
            source: "clipboardFallback"
        )
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .selectionUnavailable, sourceAppName: "Preview", sourceBundleID: nil),
                retrySuccess,
            ],
            decision: .enableAndRetry
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: 7, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .captured(retrySuccess))
        XCTAssertEqual(dependencies.preferences.enhancedTextCaptureWrites, [true])
        XCTAssertEqual(
            requests.map(\.allowsClipboardFallback),
            [false, true]
        )
        XCTAssertEqual(dependencies.prompt.presentationCount, 1)
        XCTAssertEqual(dependencies.preferences.snapshotReadCount, 1)
    }

    func testDeclineReturnsInitialSelectionUnavailableFailure() async {
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .selectionUnavailable, sourceAppName: nil, sourceBundleID: nil)
            ],
            decision: .decline
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .failed(.selectionUnavailable))
        XCTAssertEqual(dependencies.preferences.enhancedTextCaptureWrites, [])
        XCTAssertEqual(requests.count, 1)
    }

    func testCancelledPromptReturnsCancelled() async {
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .selectionUnavailable, sourceAppName: nil, sourceBundleID: nil)
            ],
            decision: .cancelled
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)

        XCTAssertEqual(outcome, .cancelled)
    }

    func testRetryFailureReturnsRetryFailureReason() async {
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .selectionUnavailable, sourceAppName: nil, sourceBundleID: nil),
                .failure(reason: .clipboardFallbackUnavailable, sourceAppName: nil, sourceBundleID: nil),
            ],
            decision: .enableAndRetry
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)

        XCTAssertEqual(outcome, .failed(.clipboardFallbackUnavailable))
    }

    func testEnhancedCaptureAlreadyEnabledUsesFallbackInitiallyWithoutPrompting() async {
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .clipboardFallbackUnavailable, sourceAppName: nil, sourceBundleID: nil)
            ],
            enhancedTextCapture: true
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .failed(.clipboardFallbackUnavailable))
        XCTAssertEqual(
            requests.map(\.allowsClipboardFallback),
            [true]
        )
        XCTAssertEqual(dependencies.prompt.presentationCount, 0)
    }

    func testNonUserTriggeredSelectionFailureDoesNotPrompt() async {
        let dependencies = makeDependencies(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: nil, sourceBundleID: nil)
        ])

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: false)

        XCTAssertEqual(outcome, .failed(.selectionUnavailable))
        XCTAssertEqual(dependencies.prompt.presentationCount, 0)
    }

    func testMalformedInitialResultReturnsInvalidResultWithoutPrompting() async {
        let dependencies = makeDependencies(results: [malformedResult()])

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .invalidResult)
        XCTAssertEqual(dependencies.prompt.presentationCount, 0)
        XCTAssertEqual(requests.count, 1)
    }

    func testMalformedAcceptedRetryReturnsInvalidResult() async {
        let dependencies = makeDependencies(
            results: [
                .failure(reason: .selectionUnavailable, sourceAppName: nil, sourceBundleID: nil),
                malformedResult(),
            ],
            decision: .enableAndRetry
        )

        let outcome = await dependencies.workflow.capture(targetAppPID: nil, userTriggered: true)
        let requests = await dependencies.provider.recordedRequests()

        XCTAssertEqual(outcome, .invalidResult)
        XCTAssertEqual(dependencies.prompt.presentationCount, 1)
        XCTAssertEqual(
            requests.map(\.allowsClipboardFallback),
            [false, true]
        )
    }

    private func makeDependencies(
        results: [TextCaptureResult],
        enhancedTextCapture: Bool = false,
        decision: EnhancedTextCapturePromptDecision = .decline
    ) -> Dependencies {
        let provider = WorkflowTextCaptureProvider(results: results)
        let preferences = WorkflowCapturePreferences(enhancedTextCapture: enhancedTextCapture)
        let prompt = WorkflowEnhancedCapturePrompt(decision: decision)
        let workflow = CaptureWorkflow(
            textCaptureProvider: provider,
            capturePreferences: preferences,
            enhancedTextCapturePrompt: prompt
        )
        return Dependencies(
            workflow: workflow,
            provider: provider,
            preferences: preferences,
            prompt: prompt
        )
    }

    private func malformedResult() -> TextCaptureResult {
        TextCaptureResult(
            text: nil,
            sourceAppName: nil,
            sourceBundleID: nil,
            source: "none",
            failureReason: nil
        )
    }
}

@MainActor
private struct Dependencies {
    let workflow: CaptureWorkflow
    let provider: WorkflowTextCaptureProvider
    let preferences: WorkflowCapturePreferences
    let prompt: WorkflowEnhancedCapturePrompt
}

private actor WorkflowTextCaptureProvider: TextCaptureProvider {
    private var requests: [TextCaptureRequest] = []
    private var results: [TextCaptureResult]

    init(results: [TextCaptureResult]) {
        self.results = results
    }

    func captureSelectedText(_ request: TextCaptureRequest) async -> TextCaptureResult {
        requests.append(request)
        return results.removeFirst()
    }

    func recordedRequests() -> [TextCaptureRequest] {
        requests
    }
}

private final class WorkflowCapturePreferences:
    CapturePreferencesReading,
    CapturePreferencesWriting,
    @unchecked Sendable
{
    var enhancedTextCapture: Bool
    private(set) var snapshotReadCount = 0
    private(set) var enhancedTextCaptureWrites: [Bool] = []

    init(enhancedTextCapture: Bool) {
        self.enhancedTextCapture = enhancedTextCapture
    }

    func captureSnapshot() -> CapturePreferencesSnapshot {
        snapshotReadCount += 1
        return CapturePreferencesSnapshot(enhancedTextCapture: enhancedTextCapture)
    }

    func setEnhancedTextCapture(_ enabled: Bool) {
        enhancedTextCaptureWrites.append(enabled)
        enhancedTextCapture = enabled
    }
}

@MainActor
private final class WorkflowEnhancedCapturePrompt: EnhancedTextCapturePrompting {
    let decision: EnhancedTextCapturePromptDecision
    private(set) var presentationCount = 0

    init(decision: EnhancedTextCapturePromptDecision) {
        self.decision = decision
    }

    func promptToEnableEnhancedTextCapture() async -> EnhancedTextCapturePromptDecision {
        presentationCount += 1
        return decision
    }
}
