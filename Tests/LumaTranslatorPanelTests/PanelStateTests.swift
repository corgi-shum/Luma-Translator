import XCTest
@testable import LumaTranslatorPanel

final class PanelStateTests: XCTestCase {
    func testOutsideClickDismissesOnlyWhenUnpinnedAndNotStreaming() {
        XCTAssertTrue(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: false, streamingState: .idle))
        XCTAssertTrue(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: false, streamingState: .completed))
        XCTAssertTrue(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: false, streamingState: .cancelled))
        XCTAssertFalse(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: false, streamingState: .streaming))
        XCTAssertFalse(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: true, streamingState: .idle))
        XCTAssertFalse(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: true, streamingState: .completed))
        XCTAssertFalse(PanelDismissalPolicy.shouldDismissForOutsideClick(isPinned: true, streamingState: .streaming))
    }

    func testRetriggerKeepsPositionOnlyWhenPinned() {
        XCTAssertFalse(PanelRetriggerPolicy.shouldKeepPosition(isPinned: false))
        XCTAssertTrue(PanelRetriggerPolicy.shouldKeepPosition(isPinned: true))
    }

    func testScrollFollowPausesWhenUserLeavesBottom() {
        XCTAssertEqual(ScrollFollowState.next(current: .followingBottom, isNearBottom: true), .followingBottom)
        XCTAssertEqual(ScrollFollowState.next(current: .followingBottom, isNearBottom: false), .userReadingHistory)
        XCTAssertEqual(ScrollFollowState.next(current: .userReadingHistory, isNearBottom: false), .userReadingHistory)
        XCTAssertEqual(ScrollFollowState.next(current: .userReadingHistory, isNearBottom: true), .followingBottom)
    }

    func testPanelActionsAreHiddenWhileStreaming() {
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .streaming, translatedText: ""),
            PanelActionAvailability(canCopy: false, canRetranslate: false)
        )
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .streaming, translatedText: "Partial"),
            PanelActionAvailability(canCopy: false, canRetranslate: false)
        )
    }

    func testPanelActionsAllowCopyOnlyForCompletedNonEmptyText() {
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .completed, translatedText: "Done"),
            PanelActionAvailability(canCopy: true, canRetranslate: true)
        )
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .completed, translatedText: ""),
            PanelActionAvailability(canCopy: false, canRetranslate: true)
        )
    }

    func testPanelActionsAllowRetranslateOnlyAfterCancellation() {
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .cancelled, translatedText: "Partial"),
            PanelActionAvailability(canCopy: false, canRetranslate: true)
        )
        XCTAssertEqual(
            PanelActionPolicy.availability(streamingState: .idle, translatedText: ""),
            PanelActionAvailability(canCopy: false, canRetranslate: false)
        )
    }
}
