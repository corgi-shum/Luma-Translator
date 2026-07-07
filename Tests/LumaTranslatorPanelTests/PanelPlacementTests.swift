import XCTest
@testable import LumaTranslatorPanel

final class PanelPlacementTests: XCTestCase {
    func testPlacesPanelLowerRightWhenThereIsRoom() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 900)
        let frame = PanelPlacement.frame(
            near: CGPoint(x: 300, y: 500),
            size: CGSize(width: 420, height: 128),
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(frame.origin.x, 314)
        XCTAssertEqual(frame.origin.y, 358)
        XCTAssertEqual(frame.size.width, 420)
        XCTAssertEqual(frame.size.height, 128)
    }

    func testFlipsLeftNearRightEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let frame = PanelPlacement.frame(
            near: CGPoint(x: 760, y: 300),
            size: CGSize(width: 420, height: 128),
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(frame.origin.x, 326)
        XCTAssertGreaterThanOrEqual(frame.minX, 12)
        XCTAssertLessThanOrEqual(frame.maxX, 788)
    }

    func testFlipsAboveNearBottomEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let frame = PanelPlacement.frame(
            near: CGPoint(x: 200, y: 40),
            size: CGSize(width: 420, height: 128),
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(frame.origin.y, 54)
        XCTAssertGreaterThanOrEqual(frame.minY, 12)
        XCTAssertLessThanOrEqual(frame.maxY, 588)
    }

    func testClampsInsideVisibleFrameWhenPanelIsLarge() {
        let visibleFrame = CGRect(x: 100, y: 100, width: 460, height: 240)
        let frame = PanelPlacement.frame(
            near: CGPoint(x: 120, y: 120),
            size: CGSize(width: 420, height: 220),
            visibleFrame: visibleFrame
        )

        XCTAssertGreaterThanOrEqual(frame.minX, 112)
        XCTAssertGreaterThanOrEqual(frame.minY, 112)
        XCTAssertLessThanOrEqual(frame.maxX, 548)
        XCTAssertLessThanOrEqual(frame.maxY, 328)
    }

    func testMenuBarFramePlacesPanelNearUpperRight() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 900)

        let frame = PanelPlacement.menuBarFrame(
            size: CGSize(width: 420, height: 220),
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(frame.origin.x, 1200 - 12 - 420)
        XCTAssertEqual(frame.origin.y, 900 - 12 - 220)
        XCTAssertEqual(frame.size.width, 420)
        XCTAssertEqual(frame.size.height, 220)
    }

    func testMenuBarFrameClampsOversizedPanelInsideVisibleFrame() {
        let visibleFrame = CGRect(x: 100, y: 100, width: 300, height: 180)

        let frame = PanelPlacement.menuBarFrame(
            size: CGSize(width: 420, height: 220),
            visibleFrame: visibleFrame
        )

        XCTAssertGreaterThanOrEqual(frame.minX, visibleFrame.minX + 12)
        XCTAssertGreaterThanOrEqual(frame.minY, visibleFrame.minY + 12)
        XCTAssertLessThanOrEqual(frame.maxX, visibleFrame.maxX - 12)
        XCTAssertLessThanOrEqual(frame.maxY, visibleFrame.maxY - 12)
        XCTAssertEqual(frame.width, 276)
        XCTAssertEqual(frame.height, 156)
    }

    func testMenuBarFrameHandlesVisibleFrameSmallerThanMargins() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 10, height: 10)

        let frame = PanelPlacement.menuBarFrame(
            size: CGSize(width: 420, height: 220),
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(frame.origin.x, visibleFrame.midX)
        XCTAssertEqual(frame.origin.y, visibleFrame.midY)
        XCTAssertEqual(frame.width, 0)
        XCTAssertEqual(frame.height, 0)
    }

    func testMaxHeightUsesVisibleFrameRatioWhenBelowCap() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 800, height: 600)

        let maxHeight = PanelPlacement.maxHeight(for: visibleFrame)

        XCTAssertEqual(maxHeight, visibleFrame.height * PanelConstants.maxVisibleFrameRatio)
    }

    func testMaxHeightCapsLargeVisibleFrame() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1600, height: 2000)

        let maxHeight = PanelPlacement.maxHeight(for: visibleFrame)

        XCTAssertEqual(maxHeight, PanelConstants.maxHeightCap)
    }
}
