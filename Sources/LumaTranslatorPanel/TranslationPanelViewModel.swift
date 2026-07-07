import AppKit
import CoreGraphics
import Foundation
import Observation
import LumaTranslatorCore

@MainActor
@Observable
public final class TranslationPanelViewModel {
    public var translatedText = ""
    public var originalText = ""
    public var isPinned = false
    public var streamingState: StreamingState = .idle
    public var didCopyTranslation = false
    public private(set) var retiringActionAvailability: PanelActionAvailability?
    public private(set) var isActionRowRetirementVisible = false
    public var scrollFollowState: ScrollFollowState = .followingBottom
    public var contentHeight: CGFloat = PanelConstants.initialHeight
    public var boundedMaxPanelHeight: CGFloat = PanelConstants.maxHeightCap
    public var layoutMetrics = StreamingLayoutMetrics(
        textWidth: PanelConstants.width - PanelConstants.horizontalPadding * 2)
    public var candidateReleasedText: String?
    var pendingReleasedText: String?
    public var requestedPanelHeight: CGFloat?
    public var currentPanelHeight: CGFloat = PanelConstants.initialHeight
    public var visibleContentHeight: CGFloat = 0
    public var supplementalContentHeight: CGFloat = 0
    public var isOriginalTextExpanded = false
    public var isPanelAtMaxHeight: Bool = false
    var usesLayoutPreflight = true
    var usesSynchronousCandidateMeasurement = true
    public var candidateMeasurementID = 0
    private(set) var heightReservationGeneration = 0

    private var streamTask: Task<Void, Never>?
    private var streamBuffer: StreamBuffer?
    private var streamGeneration = 0
    private var releaseBacklog = ""
    private var measuredPanelChromeHeightWithoutActionRow: CGFloat?
    public var onStreamCompleted: ((String) -> Void)?

    public init() {}

    public var isStreaming: Bool {
        streamingState == .streaming
    }

    public var isWaitingForFirstStreamText: Bool {
        streamingState == .streaming && translatedText.isEmpty
    }

    public var isInternalScrollingEnabled: Bool {
        contentHeight + panelChromeHeight(excluding: supplementalContentHeight) > boundedMaxPanelHeight
    }

    public var actionAvailability: PanelActionAvailability {
        PanelActionPolicy.availability(
            streamingState: streamingState,
            translatedText: translatedText
        )
    }

    public func markTranslationCopied() {
        didCopyTranslation = true
    }

    public func clearCopyFeedback() {
        didCopyTranslation = false
    }

    public func setOriginalText(_ text: String) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedText != originalText {
            isOriginalTextExpanded = false
        }
        originalText = trimmedText
    }

    public func beginActionRowRetirementIfNeeded() {
        let availability = actionAvailability
        guard availability.canCopy || availability.canRetranslate else { return }
        retiringActionAvailability = availability
        isActionRowRetirementVisible = true
    }

    public func fadeOutActionRowRetirement() {
        guard retiringActionAvailability != nil else { return }
        isActionRowRetirementVisible = false
    }

    public func clearActionRowRetirement() {
        retiringActionAvailability = nil
        isActionRowRetirementVisible = false
    }

    public func prepareForRetranslation(keepPin: Bool) {
        resetStreamState(keepPin: keepPin, clearsActionRowRetirement: false)
        didCopyTranslation = false
        streamingState = .streaming
    }

    public func togglePin() {
        isPinned.toggle()
    }

    public func resetForNewStream(keepPin: Bool) {
        resetStreamState(keepPin: keepPin, clearsActionRowRetirement: true)
    }

    private func resetStreamState(keepPin: Bool, clearsActionRowRetirement: Bool) {
        cancelStream(markCancelled: false)
        clearRowReservationState()
        translatedText = ""
        if clearsActionRowRetirement {
            originalText = ""
            isOriginalTextExpanded = false
        }
        didCopyTranslation = false
        if clearsActionRowRetirement {
            clearActionRowRetirement()
        }
        isPinned = keepPin ? isPinned : false
        streamingState = .idle
        scrollFollowState = .followingBottom
        contentHeight = PanelConstants.initialHeight - PanelConstants.verticalPadding * 2
        boundedMaxPanelHeight = PanelConstants.maxHeightCap
        currentPanelHeight = PanelConstants.initialHeight
        visibleContentHeight = 0
        supplementalContentHeight = 0
        isPanelAtMaxHeight = false
        measuredPanelChromeHeightWithoutActionRow = nil
    }

    public func prepareForVisibleRelease(_ text: String) {
        guard !text.isEmpty else { return }

        guard usesLayoutPreflight else {
            translatedText += text
            return
        }

        if candidateReleasedText == nil, pendingReleasedText == nil {
            setCandidateReleasedText(text)
            applySynchronousCandidateMeasurementIfNeeded()
        } else {
            releaseBacklog += text
        }
    }

    public func applyCandidateMeasurement(height candidateContentHeight: CGFloat) {
        guard let candidateReleasedText else { return }

        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: contentHeight,
            candidateContentHeight: candidateContentHeight,
            currentPanelHeight: currentTranslationPanelHeight,
            boundedMaxPanelHeight: boundedMaxPanelHeight,
            metrics: layoutMetrics,
            currentVisibleContentHeight: measuredVisibleContentHeight,
            pendingTargetPanelHeight: requestedPanelHeight
        )

        switch decision {
        case .appendNow:
            appendCandidate(candidateReleasedText)
            promoteBacklogToCandidate()
        case .appendAndReserve(let targetPanelHeight):
            appendCandidate(candidateReleasedText)
            requestPanelHeight(targetPanelHeight)
            promoteBacklogToCandidate()
        case .reserve(let targetPanelHeight), .gateUntilHeight(let targetPanelHeight):
            requestPanelHeight(targetPanelHeight)
            pendingReleasedText = candidateReleasedText
            clearCandidateReleasedText()
        }
    }

    public func panelHeightDidSettle(_ height: CGFloat, reservationGeneration: Int? = nil) {
        currentPanelHeight = height

        if let reservationGeneration, reservationGeneration != heightReservationGeneration {
            return
        }

        let settledTranslationHeight = max(0, height - supplementalContentHeight)
        guard let requestedPanelHeight, settledTranslationHeight + 0.5 >= requestedPanelHeight else {
            return
        }

        self.requestedPanelHeight = nil
        if let pendingReleasedText {
            translatedText += pendingReleasedText
            self.pendingReleasedText = nil
        }
        promoteBacklogToCandidate()
    }

    func clearRowReservationState() {
        clearCandidateReleasedText()
        pendingReleasedText = nil
        requestedPanelHeight = nil
        releaseBacklog = ""
        heightReservationGeneration += 1
    }

    private func appendCandidate(_ text: String) {
        translatedText += text
        clearCandidateReleasedText()
    }

    private func requestPanelHeight(_ targetPanelHeight: CGFloat) {
        if let requestedPanelHeight, abs(requestedPanelHeight - targetPanelHeight) < 0.5 {
            return
        }

        requestedPanelHeight = targetPanelHeight
        heightReservationGeneration += 1
    }

    private func promoteBacklogToCandidate() {
        guard candidateReleasedText == nil, pendingReleasedText == nil, !releaseBacklog.isEmpty else {
            return
        }

        setCandidateReleasedText(releaseBacklog)
        releaseBacklog = ""
        applySynchronousCandidateMeasurementIfNeeded()
    }

    private func setCandidateReleasedText(_ text: String) {
        candidateReleasedText = text
        candidateMeasurementID += 1
    }

    private func clearCandidateReleasedText() {
        guard candidateReleasedText != nil else { return }
        candidateReleasedText = nil
        candidateMeasurementID += 1
    }

    private func applySynchronousCandidateMeasurementIfNeeded() {
        guard usesSynchronousCandidateMeasurement, candidateReleasedText != nil else { return }
        applyCandidateMeasurement(height: measuredCandidateContentHeight())
    }

    private func measuredCandidateContentHeight() -> CGFloat {
        guard let candidateReleasedText else { return contentHeight }

        let text = translatedText + candidateReleasedText
        let font = NSFont.systemFont(ofSize: layoutMetrics.fontSize)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = layoutMetrics.lineSpacing

        let attributedText = NSAttributedString(
            string: text,
            attributes: [
                .font: font,
                .paragraphStyle: paragraphStyle,
            ]
        )
        let boundingRect = attributedText.boundingRect(
            with: CGSize(width: layoutMetrics.textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(boundingRect.height)
    }

    func targetPanelHeight(maxHeight: CGFloat, additionalContentHeight: CGFloat = 0) -> CGFloat {
        let supplementalHeight = max(0, additionalContentHeight)
        return targetPanelHeight(
            maxHeight: maxHeight,
            supplementalHeight: supplementalHeight,
            includesSupplementalHeight: true
        )
    }

    func isTranslationAtMaxHeight(maxHeight: CGFloat, additionalContentHeight: CGFloat = 0) -> Bool {
        let supplementalHeight = max(0, additionalContentHeight)
        let translationTargetHeight = targetPanelHeight(
            maxHeight: maxHeight,
            supplementalHeight: supplementalHeight,
            includesSupplementalHeight: false
        )
        return abs(translationTargetHeight - maxHeight) < 1
    }

    private func targetPanelHeight(
        maxHeight: CGFloat,
        supplementalHeight: CGFloat,
        includesSupplementalHeight: Bool
    ) -> CGFloat {
        let measuredChromeHeight = panelChromeHeight(excluding: supplementalHeight)
        let actionRowReserve = actionBarReservedHeight
        let missingActionRowReserve = missingActionBarReservedHeight(measuredChromeHeight: measuredChromeHeight)
        let includedSupplementalHeight = includesSupplementalHeight ? supplementalHeight : 0
        let effectiveMaxHeight = maxHeight + includedSupplementalHeight
        let paddedContentHeight =
            contentHeight + PanelConstants.verticalPadding * 2 + actionRowReserve + includedSupplementalHeight
        let contentTarget = contentHeight + measuredChromeHeight + missingActionRowReserve + includedSupplementalHeight
        let minimumHeight = PanelConstants.initialHeight + actionRowReserve + includedSupplementalHeight
        let streamingFloor =
            streamingState == .streaming
            ? currentTranslationPanelHeight + includedSupplementalHeight
            : 0
        let measuredTarget = min(
            max(minimumHeight, contentTarget, paddedContentHeight, streamingFloor), effectiveMaxHeight)
        guard let requestedPanelHeight else {
            return measuredTarget
        }
        return min(max(measuredTarget, requestedPanelHeight + includedSupplementalHeight), effectiveMaxHeight)
    }

    private var measuredVisibleContentHeight: CGFloat? {
        visibleContentHeight > 0 ? visibleContentHeight : nil
    }

    private var currentTranslationPanelHeight: CGFloat {
        max(0, currentPanelHeight - supplementalContentHeight)
    }

    private func panelChromeHeight(excluding supplementalHeight: CGFloat = 0) -> CGFloat {
        guard visibleContentHeight > 0 else {
            return PanelConstants.verticalPadding * 2
        }
        let minimumChromeHeight = PanelConstants.verticalPadding * 2
        let rawChromeHeight = currentPanelHeight - visibleContentHeight
        let adjustedChromeHeight =
            if supplementalHeight > 0,
                rawChromeHeight - supplementalHeight >= minimumChromeHeight
            {
                rawChromeHeight - supplementalHeight
            } else {
                rawChromeHeight
            }
        let chromeHeight = max(minimumChromeHeight, adjustedChromeHeight)
        if canRecordActionlessChromeBaseline {
            measuredPanelChromeHeightWithoutActionRow = chromeHeight
        }
        return chromeHeight
    }

    private var actionBarReservedHeight: CGFloat {
        let availability = actionAvailability
        return availability.canCopy || availability.canRetranslate ? PanelConstants.actionBarReservedHeight : 0
    }

    private func missingActionBarReservedHeight(measuredChromeHeight: CGFloat) -> CGFloat {
        guard actionBarReservedHeight > 0 else {
            if canRecordActionlessChromeBaseline {
                measuredPanelChromeHeightWithoutActionRow = measuredChromeHeight
            }
            return 0
        }

        let baselineChromeHeight = measuredPanelChromeHeightWithoutActionRow ?? measuredChromeHeight
        return max(0, baselineChromeHeight + actionBarReservedHeight - measuredChromeHeight)
    }

    private var canRecordActionlessChromeBaseline: Bool {
        visibleContentHeight > 0 && actionBarReservedHeight == 0 && retiringActionAvailability == nil
    }

    /// Starts a real translation stream (as opposed to mock).
    public func startRealStream(_ stream: AsyncStream<TranslationStreamEvent>) {
        cancelStream(markCancelled: false)
        streamGeneration += 1
        let generation = streamGeneration
        translatedText = ""
        streamingState = .streaming
        scrollFollowState = .followingBottom

        let buffer = StreamBuffer()
        buffer.onRelease = { [weak self] text in
            self?.prepareForVisibleRelease(text)
        }
        buffer.onFinish = { [weak self] in
            guard let self, self.streamGeneration == generation else { return }
            self.streamingState = .completed
            self.streamBuffer = nil
            self.onStreamCompleted?(self.translatedText)
        }
        streamBuffer = buffer
        buffer.start()

        streamTask = Task { [weak self] in
            for await event in stream {
                if Task.isCancelled {
                    buffer.stop()
                    if generation == self?.streamGeneration { self?.streamingState = .cancelled }
                    return
                }
                guard generation == self?.streamGeneration else { buffer.stop(); return }
                switch event {
                case .token(let chunk):
                    buffer.enqueue(chunk)
                case .failed(let error):
                    self?.finishFailedStream(buffer: buffer, error: error)
                    return
                }
            }
            buffer.markFinished()
        }
    }

    /// Starts a mock stream. Returns after all chunks are enqueued into the buffer.
    /// The buffer drains asynchronously; `.completed` is set by the buffer's onFinish
    /// callback after all characters are released, not when this function returns.
    public func startMockStream(delayNanoseconds: UInt64 = MockTranslationStream.defaultDelayNanoseconds) async {
        cancelStream(markCancelled: false)
        streamGeneration += 1
        let generation = streamGeneration
        await runMockStream(delayNanoseconds: delayNanoseconds, generation: generation)
    }

    /// Starts a mock stream in a background task. The stream and buffer run asynchronously;
    /// `.completed` is set by the buffer's onFinish callback after all characters are released.
    public func startMockStreamInBackground(delayNanoseconds: UInt64 = MockTranslationStream.defaultDelayNanoseconds) {
        cancelStream(markCancelled: false)
        streamGeneration += 1
        let generation = streamGeneration
        streamTask = Task { [weak self] in
            await self?.runMockStream(delayNanoseconds: delayNanoseconds, generation: generation)
        }
    }

    public func cancelStream(markCancelled: Bool = true) {
        streamBuffer?.stop()
        streamBuffer = nil
        streamTask?.cancel()
        streamTask = nil
        streamGeneration += 1
        clearRowReservationState()
        if markCancelled {
            clearActionRowRetirement()
        }
        if markCancelled, streamingState == .streaming {
            streamingState = .cancelled
        }
    }

    private func runMockStream(delayNanoseconds: UInt64, generation: Int) async {
        guard generation == streamGeneration else { return }

        translatedText = ""
        streamingState = .streaming
        scrollFollowState = .followingBottom

        let buffer = StreamBuffer()
        buffer.onRelease = { [weak self] text in
            self?.prepareForVisibleRelease(text)
        }
        buffer.onFinish = { [weak self] in
            guard let self, self.streamGeneration == generation else { return }
            self.streamingState = .completed
            self.streamBuffer = nil
            self.onStreamCompleted?(self.translatedText)
        }
        streamBuffer = buffer
        buffer.start()

        let stream = MockTranslationStream.make(delayNanoseconds: delayNanoseconds)
        for await event in stream {
            if Task.isCancelled {
                buffer.stop()
                if generation == streamGeneration { streamingState = .cancelled }
                return
            }
            guard generation == streamGeneration else { buffer.stop(); return }
            switch event {
            case .token(let chunk):
                buffer.enqueue(chunk)
            case .failed(let error):
                finishFailedStream(buffer: buffer, error: error)
                return
            }
        }

        buffer.markFinished()
    }

    private func finishFailedStream(buffer: StreamBuffer, error: TranslationErrorPresentation) {
        while buffer.bufferedCharacterCount > 0 {
            buffer.manualTick()
        }
        commitPendingFailureText()
        buffer.stop()
        streamBuffer = nil
        clearRowReservationState()
        streamingState = .failed(error)
    }

    private func commitPendingFailureText() {
        if let candidateReleasedText {
            translatedText += candidateReleasedText
        }
        if let pendingReleasedText {
            translatedText += pendingReleasedText
        }
        if !releaseBacklog.isEmpty {
            translatedText += releaseBacklog
        }
    }

    public func updateScrollFollow(isNearBottom: Bool) {
        scrollFollowState = ScrollFollowState.next(
            current: scrollFollowState,
            isNearBottom: isNearBottom
        )
    }

}
