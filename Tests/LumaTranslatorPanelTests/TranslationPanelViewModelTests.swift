import XCTest
import LumaTranslatorCore
@testable import LumaTranslatorPanel

@MainActor
final class TranslationPanelViewModelTests: XCTestCase {
    func testResetClearsTextAndRestoresDefaults() {
        let model = TranslationPanelViewModel()
        model.translatedText = "Existing"
        model.isPinned = true
        model.streamingState = .completed
        model.contentHeight = 400
        model.scrollFollowState = .userReadingHistory
        model.isPanelAtMaxHeight = true

        model.resetForNewStream(keepPin: true)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertTrue(model.isPinned)
        XCTAssertEqual(model.streamingState, .idle)
        XCTAssertEqual(model.contentHeight, PanelConstants.initialHeight - PanelConstants.verticalPadding * 2)
        XCTAssertEqual(model.scrollFollowState, .followingBottom)
        XCTAssertFalse(model.isPanelAtMaxHeight)
    }

    func testSetOriginalTextTrimsWhitespace() {
        let model = TranslationPanelViewModel()

        model.setOriginalText("  Hello world  \n")

        XCTAssertEqual(model.originalText, "Hello world")
    }

    func testResetForNewStreamClearsOriginalText() {
        let model = TranslationPanelViewModel()
        model.setOriginalText("Original")

        model.resetForNewStream(keepPin: true)

        XCTAssertEqual(model.originalText, "")
    }

    func testPrepareForRetranslationKeepsOriginalText() {
        let model = TranslationPanelViewModel()
        model.setOriginalText("Original")

        model.prepareForRetranslation(keepPin: true)

        XCTAssertEqual(model.originalText, "Original")
    }

    func testPrepareForRetranslationKeepsOriginalTextExpansionState() {
        let model = TranslationPanelViewModel()
        model.setOriginalText("Original")
        model.isOriginalTextExpanded = true

        model.prepareForRetranslation(keepPin: true)

        XCTAssertTrue(model.isOriginalTextExpanded)
    }

    func testSetOriginalTextCollapsesExpansionOnlyWhenTextChanges() {
        let model = TranslationPanelViewModel()
        model.setOriginalText("Original")
        model.isOriginalTextExpanded = true

        model.setOriginalText("  Original  ")
        XCTAssertTrue(model.isOriginalTextExpanded)

        model.setOriginalText("Different original")
        XCTAssertFalse(model.isOriginalTextExpanded)
    }

    func testOriginalTextLayoutDoesNotBlockFirstVisibleReleaseBehindPanelResize() {
        let model = TranslationPanelViewModel()
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.candidateReleasedText)
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testTogglePinChangesPinnedState() {
        let model = TranslationPanelViewModel()
        XCTAssertFalse(model.isPinned)
        model.togglePin()
        XCTAssertTrue(model.isPinned)
        model.togglePin()
        XCTAssertFalse(model.isPinned)
    }

    func testContentHeightTargetUsesPaddingAndInitialHeight() {
        let model = TranslationPanelViewModel()
        model.contentHeight = 40
        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), 220)

        model.contentHeight = 240
        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), 272)

        model.contentHeight = 900
        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), 520)
    }

    func testResetRestoresBoundedMaxPanelHeight() {
        let model = TranslationPanelViewModel()
        model.boundedMaxPanelHeight = 320

        model.resetForNewStream(keepPin: false)

        XCTAssertEqual(model.boundedMaxPanelHeight, PanelConstants.maxHeightCap)
    }

    func testInternalScrollingReflectsContentAgainstBoundedMaxHeight() {
        let model = TranslationPanelViewModel()
        model.boundedMaxPanelHeight = 320

        model.contentHeight = 240
        XCTAssertFalse(model.isInternalScrollingEnabled)

        model.contentHeight = 520
        XCTAssertTrue(model.isInternalScrollingEnabled)
    }

    func testInternalScrollingBoundaryUsesPadding() {
        let model = TranslationPanelViewModel()
        model.boundedMaxPanelHeight = 320
        model.contentHeight = 320 - PanelConstants.verticalPadding * 2

        XCTAssertFalse(model.isInternalScrollingEnabled)

        model.contentHeight += 1

        XCTAssertTrue(model.isInternalScrollingEnabled)
    }

    func testWaitingForFirstStreamTextOnlyWhenStreamingAndTextIsEmpty() {
        let model = TranslationPanelViewModel()

        model.streamingState = .idle
        model.translatedText = ""
        XCTAssertFalse(model.isWaitingForFirstStreamText)

        model.streamingState = .streaming
        model.translatedText = ""
        XCTAssertTrue(model.isWaitingForFirstStreamText)

        model.streamingState = .streaming
        model.translatedText = "Hello"
        XCTAssertFalse(model.isWaitingForFirstStreamText)

        model.streamingState = .completed
        model.translatedText = ""
        XCTAssertFalse(model.isWaitingForFirstStreamText)

        model.streamingState = .cancelled
        model.translatedText = ""
        XCTAssertFalse(model.isWaitingForFirstStreamText)
    }

    func testActionAvailabilityReflectsStreamingState() {
        let model = TranslationPanelViewModel()

        model.streamingState = .streaming
        model.translatedText = "Partial"
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: false, canRetranslate: false))

        model.streamingState = .completed
        model.translatedText = "Done"
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: true, canRetranslate: true))

        model.streamingState = .cancelled
        model.translatedText = "Partial"
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: false, canRetranslate: true))
    }

    func testStreamCompletionCallbackReceivesFinalText() {
        let model = TranslationPanelViewModel()
        var completedText: String?
        model.onStreamCompleted = { text in
            completedText = text
        }

        model.startRealStream(
            AsyncStream { continuation in
                continuation.yield(.token("Done"))
                continuation.finish()
            }
        )

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, completedText == nil {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(completedText, "Done")
    }

    func testFailedEventBeforeTokensStoresErrorAndEnablesRetryOnly() {
        let model = TranslationPanelViewModel()
        let error = TranslationErrorPresentation(messageKey: "panel.error.timeout", detail: "30s timeout")

        model.startRealStream(
            AsyncStream { continuation in
                continuation.yield(.failed(error))
                continuation.finish()
            }
        )

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, model.streamingState != .failed(error) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.streamingState, .failed(error))
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: false, canRetranslate: true))
    }

    func testFailedEventAfterTokensPreservesPartialTextAndAllowsCopy() {
        let model = TranslationPanelViewModel()
        let error = TranslationErrorPresentation(messageKey: "panel.error.network", detail: "Cannot connect")

        model.startRealStream(
            AsyncStream { continuation in
                continuation.yield(.token("Partial"))
                continuation.yield(.failed(error))
                continuation.finish()
            }
        )

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, model.streamingState != .failed(error) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(model.translatedText, "Partial")
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: true, canRetranslate: true))
    }

    func testFailedEventPreservesPartialTextWaitingForCandidateMeasurement() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        let error = TranslationErrorPresentation(messageKey: "panel.error.network", detail: "Cannot connect")

        model.startRealStream(
            AsyncStream { continuation in
                continuation.yield(.token("Partial"))
                continuation.yield(.failed(error))
                continuation.finish()
            }
        )

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, model.streamingState != .failed(error) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(model.translatedText, "Partial")
        XCTAssertNil(model.candidateReleasedText)
        XCTAssertNil(model.pendingReleasedText)
    }

    func testResetClearsFailedState() {
        let model = TranslationPanelViewModel()
        let error = TranslationErrorPresentation(messageKey: "panel.error.unknown", detail: "Broken")
        model.streamingState = .failed(error)

        model.resetForNewStream(keepPin: false)

        XCTAssertEqual(model.streamingState, .idle)
    }

    func testBeginActionRowRetirementCapturesVisibleCompletedActions() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"

        model.beginActionRowRetirementIfNeeded()

        XCTAssertEqual(
            model.retiringActionAvailability,
            PanelActionAvailability(canCopy: true, canRetranslate: true)
        )
    }

    func testBeginActionRowRetirementCapturesVisibleCancelledActions() {
        let model = TranslationPanelViewModel()
        model.streamingState = .cancelled
        model.translatedText = "Partial"

        model.beginActionRowRetirementIfNeeded()

        XCTAssertEqual(
            model.retiringActionAvailability,
            PanelActionAvailability(canCopy: false, canRetranslate: true)
        )
    }

    func testActionRowRetirementIsVisualOnlyAfterRetranslationReset() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"

        model.beginActionRowRetirementIfNeeded()
        model.prepareForRetranslation(keepPin: true)

        XCTAssertEqual(model.streamingState, .streaming)
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: false, canRetranslate: false))
        XCTAssertEqual(
            model.retiringActionAvailability,
            PanelActionAvailability(canCopy: true, canRetranslate: true)
        )
        XCTAssertTrue(model.isActionRowRetirementVisible)
    }

    func testCancelStreamClearsActionRowRetirement() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"
        model.beginActionRowRetirementIfNeeded()

        model.cancelStream()

        XCTAssertNil(model.retiringActionAvailability)
        XCTAssertFalse(model.isActionRowRetirementVisible)
    }

    func testFadeOutActionRowRetirementKeepsSnapshotButHidesIt() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"

        model.beginActionRowRetirementIfNeeded()
        model.fadeOutActionRowRetirement()

        XCTAssertEqual(
            model.retiringActionAvailability,
            PanelActionAvailability(canCopy: true, canRetranslate: true)
        )
        XCTAssertFalse(model.isActionRowRetirementVisible)
    }

    func testClearActionRowRetirementRemovesVisualRow() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"

        model.beginActionRowRetirementIfNeeded()
        model.clearActionRowRetirement()

        XCTAssertNil(model.retiringActionAvailability)
        XCTAssertFalse(model.isActionRowRetirementVisible)
    }

    func testBeginActionRowRetirementDoesNothingWhenActionsAreHidden() {
        let model = TranslationPanelViewModel()
        model.streamingState = .streaming
        model.translatedText = "Partial"

        model.beginActionRowRetirementIfNeeded()

        XCTAssertNil(model.retiringActionAvailability)
    }

    func testTargetPanelHeightReservesOneActionRowWhenCompletedActionsBecomeVisible() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"
        model.contentHeight = 40

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520),
            PanelConstants.initialHeight + PanelConstants.actionBarReservedHeight
        )
    }

    func testTargetPanelHeightReservesOneActionRowWhenOnlyRetranslateIsVisible() {
        let model = TranslationPanelViewModel()
        model.streamingState = .cancelled
        model.translatedText = "Partial"
        model.contentHeight = 40

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520),
            PanelConstants.initialHeight + PanelConstants.actionBarReservedHeight
        )
    }

    func testTargetPanelHeightDoesNotReserveActionRowWhileStreaming() {
        let model = TranslationPanelViewModel()
        model.streamingState = .streaming
        model.translatedText = "Partial"
        model.contentHeight = 40

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), PanelConstants.initialHeight)
    }

    func testCompletedActionRowExpansionIsNotAppliedTwiceAfterLayoutMeasuresRow() {
        let model = TranslationPanelViewModel()
        model.streamingState = .streaming
        model.contentHeight = 220
        model.currentPanelHeight = 300
        model.visibleContentHeight = 220

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), 300)

        model.streamingState = .completed
        model.translatedText = "Done"

        let expandedHeight = 300 + PanelConstants.actionBarReservedHeight
        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), expandedHeight)

        model.currentPanelHeight = expandedHeight

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), expandedHeight)
    }

    func testRetiringActionRowDoesNotPolluteChromeBaselineForNextCompletion() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Done"
        model.beginActionRowRetirementIfNeeded()
        model.prepareForRetranslation(keepPin: true)
        model.contentHeight = 220
        model.currentPanelHeight = 300 + PanelConstants.actionBarReservedHeight
        model.visibleContentHeight = 220

        _ = model.targetPanelHeight(maxHeight: 520)

        model.clearActionRowRetirement()
        model.currentPanelHeight = 300
        model.streamingState = .completed
        model.translatedText = "Done again"

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520),
            300 + PanelConstants.actionBarReservedHeight
        )
    }

    func testInternalScrollingDoesNotRecordSupplementalOriginalHeightInChromeBaseline() {
        let model = TranslationPanelViewModel()
        model.currentPanelHeight = 294
        model.visibleContentHeight = 160
        model.supplementalContentHeight = 74
        model.contentHeight = 190
        model.boundedMaxPanelHeight = 520

        XCTAssertFalse(model.isInternalScrollingEnabled)

        model.streamingState = .completed
        model.translatedText = "Done"

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520, additionalContentHeight: 74),
            341
        )
    }

    func testCopiedFeedbackCanBeMarkedAndCleared() {
        let model = TranslationPanelViewModel()

        XCTAssertFalse(model.didCopyTranslation)
        model.markTranslationCopied()
        XCTAssertTrue(model.didCopyTranslation)
        model.clearCopyFeedback()
        XCTAssertFalse(model.didCopyTranslation)
    }

    func testPrepareForRetranslationClearsContentAndShowsWaitingIndicator() {
        let model = TranslationPanelViewModel()
        model.translatedText = "Old translation"
        model.streamingState = .completed
        model.scrollFollowState = .userReadingHistory
        model.contentHeight = 420
        model.isPanelAtMaxHeight = true
        model.didCopyTranslation = true

        model.prepareForRetranslation(keepPin: true)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.streamingState, .streaming)
        XCTAssertEqual(model.scrollFollowState, .followingBottom)
        XCTAssertEqual(model.contentHeight, PanelConstants.initialHeight - PanelConstants.verticalPadding * 2)
        XCTAssertFalse(model.isPanelAtMaxHeight)
        XCTAssertFalse(model.didCopyTranslation)
        XCTAssertTrue(model.isWaitingForFirstStreamText)
    }

    func testPrepareForRetranslationReturnsTargetHeightToInitialHeight() {
        let model = TranslationPanelViewModel()
        model.streamingState = .completed
        model.translatedText = "Old translation"
        model.contentHeight = 420
        model.currentPanelHeight = 360
        model.visibleContentHeight = 260
        model.requestedPanelHeight = 340
        model.didCopyTranslation = true

        model.prepareForRetranslation(keepPin: true)

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520), PanelConstants.initialHeight)
        XCTAssertNil(model.requestedPanelHeight)
        XCTAssertFalse(model.didCopyTranslation)
        XCTAssertEqual(model.actionAvailability, PanelActionAvailability(canCopy: false, canRetranslate: false))
    }

    func testTargetPanelHeightUsesCurrentBoundedMaxPanelHeight() {
        let model = TranslationPanelViewModel()
        model.boundedMaxPanelHeight = 300
        model.contentHeight = 900

        XCTAssertEqual(model.targetPanelHeight(maxHeight: model.boundedMaxPanelHeight), 300)
    }

    func testTargetPanelHeightHonorsRequestedReservation() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 180
        model.currentPanelHeight = 220
        model.boundedMaxPanelHeight = 300
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 212)

        XCTAssertEqual(model.targetPanelHeight(maxHeight: model.boundedMaxPanelHeight), 244)
    }

    func testCandidateMeasurementReservesAgainstTranslationHeightExcludingSupplementalOriginalRegion() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 250
        model.currentPanelHeight = 340
        model.visibleContentHeight = 250
        model.boundedMaxPanelHeight = 320
        model.supplementalContentHeight = 80
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 300)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.pendingReleasedText, "新")
        XCTAssertEqual(model.requestedPanelHeight, 282)
    }

    func testPanelHeightSettleComparesRequestedReservationAgainstTranslationHeight() {
        let model = TranslationPanelViewModel()
        model.supplementalContentHeight = 80
        model.requestedPanelHeight = 300
        model.pendingReleasedText = "新"

        model.panelHeightDidSettle(320)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.pendingReleasedText, "新")
        XCTAssertEqual(model.requestedPanelHeight, 300)

        model.panelHeightDidSettle(380)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testStreamingTargetHeightDoesNotFallBackAfterReservedGrowthSettles() {
        let model = TranslationPanelViewModel()
        model.streamingState = .streaming
        model.contentHeight = 203
        model.currentPanelHeight = 308
        model.visibleContentHeight = 246.5

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 326), 308)
    }

    func testStreamingTargetHeightDropsStaleSupplementalHeightWhenOriginalRegionShrinks() {
        let model = TranslationPanelViewModel()
        model.streamingState = .streaming
        model.contentHeight = 40
        model.currentPanelHeight = 294
        model.visibleContentHeight = 188
        model.supplementalContentHeight = 74

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 520, additionalContentHeight: 0), 220)
    }

    func testTargetPanelHeightIncludesMeasuredPanelChrome() {
        let model = TranslationPanelViewModel()
        model.currentPanelHeight = 220
        model.visibleContentHeight = 160
        model.contentHeight = 190

        XCTAssertEqual(model.targetPanelHeight(maxHeight: 320), 250)
    }

    func testTargetPanelHeightAddsSupplementalOriginalRegionHeight() {
        let model = TranslationPanelViewModel()
        model.currentPanelHeight = 220
        model.visibleContentHeight = 160
        model.contentHeight = 190

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520, additionalContentHeight: 74),
            324
        )
        XCTAssertEqual(model.contentHeight, 190)
    }

    func testTargetPanelHeightDoesNotDoubleCountSupplementalOriginalRegionMeasuredAsChrome() {
        let model = TranslationPanelViewModel()
        model.currentPanelHeight = 294
        model.visibleContentHeight = 160
        model.contentHeight = 190

        XCTAssertEqual(
            model.targetPanelHeight(maxHeight: 520, additionalContentHeight: 74),
            324
        )
    }

    func testTranslationMaxHeightDetectionIgnoresSupplementalOriginalRegionHeight() {
        let model = TranslationPanelViewModel()
        model.currentPanelHeight = 294
        model.visibleContentHeight = 160
        model.contentHeight = 900

        XCTAssertTrue(
            model.isTranslationAtMaxHeight(maxHeight: 320, additionalContentHeight: 74)
        )
    }

    func testStartMockStreamAppendsTextAndCompletes() async {
        let model = TranslationPanelViewModel()
        model.usesLayoutPreflight = false

        await model.startMockStream(delayNanoseconds: 0)

        // After buffer integration, completion is driven by the buffer timer,
        // so we poll until the buffer drains rather than asserting immediately.
        while model.streamingState == .streaming {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(model.streamingState, .completed)
        XCTAssertTrue(model.translatedText.contains("模拟的流式翻译"))
    }

    func testStreamingAppendsTextGradually() async {
        let model = TranslationPanelViewModel()
        model.usesLayoutPreflight = false

        model.startMockStreamInBackground(delayNanoseconds: 0)

        try? await Task.sleep(nanoseconds: 100_000_000)
        let partialText = model.translatedText

        XCTAssertFalse(partialText.isEmpty)

        while model.streamingState == .streaming {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        XCTAssertEqual(model.streamingState, .completed)
        XCTAssertTrue(model.translatedText.contains("模拟的流式翻译"))
    }

    func testCancelStreamStopsBuffer() async {
        let model = TranslationPanelViewModel()
        model.usesLayoutPreflight = false
        model.startMockStreamInBackground(delayNanoseconds: 50_000_000)

        try? await Task.sleep(nanoseconds: 80_000_000)
        model.cancelStream()
        let textAfterCancel = model.translatedText

        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(model.translatedText, textAfterCancel)
        XCTAssertEqual(model.streamingState, .cancelled)
    }

    func testResetSilentlyCancelsBackgroundStreamWithoutStaleState() async throws {
        let model = TranslationPanelViewModel()
        model.usesLayoutPreflight = false

        model.startMockStreamInBackground(delayNanoseconds: 5_000_000)
        model.resetForNewStream(keepPin: true)
        try await Task.sleep(nanoseconds: 20_000_000)

        XCTAssertEqual(model.streamingState, .idle)
        XCTAssertEqual(model.translatedText, "")
    }

    func testStreamingCanBypassLayoutPreflightForHeadlessTests() async {
        let model = TranslationPanelViewModel()
        model.usesLayoutPreflight = false

        await model.startMockStream(delayNanoseconds: 0)

        while model.streamingState == .streaming {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        XCTAssertEqual(model.streamingState, .completed)
        XCTAssertTrue(model.translatedText.contains("模拟的流式翻译"))
    }

    func testReleasedTextWaitsForCandidateMeasurementBeforeAppending() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.prepareForVisibleRelease("新")

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.candidateReleasedText, "新")
    }

    func testCandidateMeasurementAppendsWhenPolicyAllowsAppendNow() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 80
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 96)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.candidateReleasedText)
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testCandidateMeasurementCanAppendAndReserveNextRow() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 100
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 122)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.candidateReleasedText)
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertEqual(model.requestedPanelHeight, 182)
    }

    func testGateWhileSameReservationIsPendingDoesNotInvalidateResizeCompletion() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 100
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 122)
        let activeReservationGeneration = model.heightReservationGeneration

        model.prepareForVisibleRelease("文")
        model.applyCandidateMeasurement(height: 123)
        model.panelHeightDidSettle(182, reservationGeneration: activeReservationGeneration)

        XCTAssertEqual(model.translatedText, "新文")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testSecondReleaseWhileCandidateAwaitingMeasurementIsQueued() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 80
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.prepareForVisibleRelease("文")
        model.applyCandidateMeasurement(height: 96)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertEqual(model.candidateReleasedText, "文")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testCandidateMeasurementIDChangesWhenBacklogPromotesToCandidate() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 80
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)

        let initialID = model.candidateMeasurementID
        model.prepareForVisibleRelease("新")
        let firstCandidateID = model.candidateMeasurementID
        model.prepareForVisibleRelease("文")

        model.applyCandidateMeasurement(height: 96)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertEqual(model.candidateReleasedText, "文")
        XCTAssertNotEqual(firstCandidateID, initialID)
        XCTAssertGreaterThan(model.candidateMeasurementID, firstCandidateID)
    }

    func testCandidateMeasurementRequestsReservationBeforeGating() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 142)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.pendingReleasedText, "新")
        XCTAssertEqual(model.requestedPanelHeight, 184)
    }

    func testHeightSettledFlushesPendingText() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 142)
        model.panelHeightDidSettle(184)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
        XCTAssertEqual(model.currentPanelHeight, 184)
    }

    func testHeightBelowRequestedTargetDoesNotFlushPendingText() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 142)
        model.panelHeightDidSettle(170)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.pendingReleasedText, "新")
        XCTAssertEqual(model.requestedPanelHeight, 184)
    }

    func testCancelPreventsLaterHeightSettlementFromFlushingPendingText() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("旧")
        model.applyCandidateMeasurement(height: 142)
        model.cancelStream()
        model.panelHeightDidSettle(184)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testStaleReservationGenerationDoesNotFlushNewPendingTextAfterReset() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("旧")
        model.applyCandidateMeasurement(height: 142)
        let staleReservationGeneration = model.heightReservationGeneration

        model.resetForNewStream(keepPin: false)
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 142)

        model.panelHeightDidSettle(184, reservationGeneration: staleReservationGeneration)

        XCTAssertEqual(model.translatedText, "")
        XCTAssertEqual(model.pendingReleasedText, "新")
        XCTAssertEqual(model.requestedPanelHeight, 184)
    }

    func testSecondReleaseWhilePendingRemainsQueuedAfterHeightSettles() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.contentHeight = 118
        model.currentPanelHeight = 160
        model.boundedMaxPanelHeight = 260
        model.layoutMetrics = StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)

        model.prepareForVisibleRelease("新")
        model.applyCandidateMeasurement(height: 142)
        model.prepareForVisibleRelease("文")
        model.panelHeightDidSettle(184)

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertEqual(model.candidateReleasedText, "文")
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }

    func testResetClearsCandidatePendingAndReservationState() {
        let model = TranslationPanelViewModel()
        model.usesSynchronousCandidateMeasurement = false
        model.prepareForVisibleRelease("旧")
        model.applyCandidateMeasurement(height: 400)
        model.resetForNewStream(keepPin: false)

        XCTAssertNil(model.candidateReleasedText)
        XCTAssertNil(model.pendingReleasedText)
        XCTAssertNil(model.requestedPanelHeight)
    }
}
