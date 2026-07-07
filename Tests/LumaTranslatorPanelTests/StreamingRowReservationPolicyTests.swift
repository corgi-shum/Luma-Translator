import XCTest
@testable import LumaTranslatorPanel

final class StreamingRowReservationPolicyTests: XCTestCase {
    func testAppendsWhenCandidateFitsCurrentVisibleSpace() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 80,
            candidateContentHeight: 96,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendNow)
    }

    func testAppendsWhenRemainingSpaceCanFitCompleteLineHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 100,
            candidateContentHeight: 106,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendNow)
    }

    func testAppendsAndReservesWhenCandidateWouldLeaveLessThanOneLine() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 100,
            candidateContentHeight: 122,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 22, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendAndReserve(targetPanelHeight: 182))
    }

    func testUsesActualVisibleContentHeightWhenProvided() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 145,
            candidateContentHeight: 170,
            currentPanelHeight: 220,
            boundedMaxPanelHeight: 320,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384),
            currentVisibleContentHeight: 160
        )

        XCTAssertEqual(decision, .reserve(targetPanelHeight: 244))
    }

    func testReservesWhenRemainingSpaceCannotFitCompleteLineHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 118,
            candidateContentHeight: 142,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )

        XCTAssertEqual(decision, .reserve(targetPanelHeight: 184))
    }

    func testReservationTargetIsCappedAtBoundedMaxHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 218,
            candidateContentHeight: 242,
            currentPanelHeight: 250,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )

        XCTAssertEqual(decision, .reserve(targetPanelHeight: 260))
    }

    func testAppendsWhenCandidateFitsNearBoundedMaxHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 118,
            candidateContentHeight: 142,
            currentPanelHeight: 250,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendNow)
    }

    func testGateWhenReservedHeightHasNotSettledNearBoundedMaxHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 218,
            candidateContentHeight: 242,
            currentPanelHeight: 250,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384),
            pendingTargetPanelHeight: 260
        )

        XCTAssertEqual(decision, .gateUntilHeight(targetPanelHeight: 260))
    }

    func testAppendsNearBoundedMaxHeightWhenCompleteLineStillFits() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 190,
            candidateContentHeight: 220,
            currentPanelHeight: 250,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendAndReserve(targetPanelHeight: 260))
    }

    func testAppendsWhenPanelAlreadyAtBoundedMaxHeight() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 240,
            candidateContentHeight: 270,
            currentPanelHeight: 260,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )

        XCTAssertEqual(decision, .appendNow)
    }

    func testLargerLineHeightProducesLargerReservationStep() {
        let small = StreamingRowReservationPolicy.decision(
            currentContentHeight: 118,
            candidateContentHeight: 142,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384)
        )
        let large = StreamingRowReservationPolicy.decision(
            currentContentHeight: 118,
            candidateContentHeight: 150,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 21, lineSpacing: 4, lineHeight: 34, textWidth: 384)
        )

        XCTAssertEqual(small, .reserve(targetPanelHeight: 184))
        XCTAssertEqual(large, .reserve(targetPanelHeight: 194))
    }

    func testGateWhenReservedHeightHasNotSettled() {
        let decision = StreamingRowReservationPolicy.decision(
            currentContentHeight: 118,
            candidateContentHeight: 142,
            currentPanelHeight: 160,
            boundedMaxPanelHeight: 260,
            metrics: StreamingLayoutMetrics(fontSize: 15, lineSpacing: 4, lineHeight: 24, textWidth: 384),
            pendingTargetPanelHeight: 184
        )

        XCTAssertEqual(decision, .gateUntilHeight(targetPanelHeight: 184))
    }
}
