import XCTest
@testable import LumaTranslatorPanel

final class ScrollOffsetReaderTests: XCTestCase {
    func testContentGrowthWhileFollowingBottomDoesNotPauseAutoFollow() {
        let previous = ScrollMetrics(viewportHeight: 100, contentHeight: 160, offsetY: 60)
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 220, offsetY: 60)

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldPauseFollowingBottom(
                previous: previous,
                current: current,
                isUserScrolling: false
            )
        )
    }

    func testUpwardOffsetChangePausesAutoFollow() {
        let previous = ScrollMetrics(viewportHeight: 100, contentHeight: 220, offsetY: 120)
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 220, offsetY: 72)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldPauseFollowingBottom(
                previous: previous,
                current: current,
                isUserScrolling: false
            )
        )
    }

    func testUserScrollAwayFromBottomPausesEvenWithoutPreviousMetrics() {
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 80)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldPauseFollowingBottom(
                previous: nil,
                current: current,
                isUserScrolling: true
            )
        )
    }

    func testContentHeightChangeDoesNotAutoScrollDuringUserScroll() {
        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                scrollFollowState: .followingBottom,
                isUserScrolling: true,
                lastMetrics: nil
            )
        )
    }

    func testContentHeightChangeAutoScrollsOnlyWhenFollowingAndUserIsNotScrolling() {
        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                scrollFollowState: .followingBottom,
                isUserScrolling: false,
                lastMetrics: nil
            )
        )
        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                scrollFollowState: .userReadingHistory,
                isUserScrolling: false,
                lastMetrics: nil
            )
        )
    }

    func testContentHeightChangeDoesNotAutoScrollWhenReadingHistoryEvenAfterUserStopsScrolling() {
        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                scrollFollowState: .userReadingHistory,
                isUserScrolling: false,
                lastMetrics: nil
            )
        )
    }

    func testContentHeightChangeDoesNotAutoScrollWhenLastKnownMetricsAreAwayFromBottom() {
        let lastMetrics = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 80)

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                scrollFollowState: .followingBottom,
                isUserScrolling: false,
                lastMetrics: lastMetrics
            )
        )
    }

    func testManualMoveAwayFromBottomPausesFollowingEvenWhenOffsetDoesNotDecrease() {
        let previous = ScrollMetrics(viewportHeight: 100, contentHeight: 220, offsetY: 96)
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 96)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldPauseFollowingBottom(
                previous: previous,
                current: current,
                isUserScrolling: true
            )
        )
    }

    func testInternalScrollingDisabledWhilePanelCanStillGrow() {
        XCTAssertFalse(
            ScrollFollowMetricsPolicy.isInternalScrollingEnabled(
                contentHeight: 240,
                maxPanelHeight: 320
            )
        )
    }

    func testInternalScrollingEnabledAfterContentExceedsMaxPanelHeight() {
        XCTAssertTrue(
            ScrollFollowMetricsPolicy.isInternalScrollingEnabled(
                contentHeight: 520,
                maxPanelHeight: 320
            )
        )
    }

    func testInternalScrollingDisabledWhenPaddedContentExactlyFitsMaxHeight() {
        let contentHeight = PanelConstants.maxHeightCap - PanelConstants.verticalPadding * 2

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.isInternalScrollingEnabled(
                contentHeight: contentHeight,
                maxPanelHeight: PanelConstants.maxHeightCap
            )
        )
    }

    func testInternalScrollingEnabledWhenPaddedContentExceedsMaxHeightByOnePoint() {
        let contentHeight = PanelConstants.maxHeightCap - PanelConstants.verticalPadding * 2 + 1

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.isInternalScrollingEnabled(
                contentHeight: contentHeight,
                maxPanelHeight: PanelConstants.maxHeightCap
            )
        )
    }

    func testJumpToLatestButtonShowsOnlyWhenReadingHistoryAndInternallyScrollable() {
        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldShowJumpToLatestButton(
                scrollFollowState: .userReadingHistory,
                isInternalScrollingEnabled: true
            )
        )

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldShowJumpToLatestButton(
                scrollFollowState: .userReadingHistory,
                isInternalScrollingEnabled: false
            )
        )

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldShowJumpToLatestButton(
                scrollFollowState: .followingBottom,
                isInternalScrollingEnabled: true
            )
        )
    }

    func testShouldAutoCorrectToBottomIsFalseWhileUserScrolling() {
        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldAutoCorrectToBottom(
                scrollFollowState: .followingBottom,
                isUserScrolling: true
            )
        )
    }

    func testUserScrollAwayFromBottomEntersReadingHistory() {
        let previous = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 160)
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 80)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldEnterReadingHistory(
                scrollFollowState: .followingBottom,
                previous: previous,
                current: current,
                isUserScrolling: true
            )
        )
    }

    func testUserScrollAwayFromBottomWithSameOffsetEntersReadingHistory() {
        let previous = ScrollMetrics(viewportHeight: 100, contentHeight: 220, offsetY: 96)
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 96)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldEnterReadingHistory(
                scrollFollowState: .followingBottom,
                previous: previous,
                current: current,
                isUserScrolling: true
            )
        )
    }

    func testReadingHistoryDoesNotReenterWhenAlreadyReadingHistory() {
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 80)

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldEnterReadingHistory(
                scrollFollowState: .userReadingHistory,
                previous: nil,
                current: current,
                isUserScrolling: true
            )
        )
    }

    func testNearBottomRestoresFollowingBottom() {
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 154)

        XCTAssertTrue(
            ScrollFollowMetricsPolicy.shouldRestoreFollowingBottom(
                scrollFollowState: .userReadingHistory,
                current: current
            )
        )
    }

    func testAwayFromBottomDoesNotRestoreFollowingBottom() {
        let current = ScrollMetrics(viewportHeight: 100, contentHeight: 260, offsetY: 80)

        XCTAssertFalse(
            ScrollFollowMetricsPolicy.shouldRestoreFollowingBottom(
                scrollFollowState: .userReadingHistory,
                current: current
            )
        )
    }
}
