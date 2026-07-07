import XCTest
@testable import LumaTranslatorPanel

@MainActor
final class StreamBufferTests: XCTestCase {
    func testManualTickReleasesCharacters() {
        let buffer = StreamBuffer()
        var released = ""
        buffer.onRelease = { released += $0 }

        buffer.enqueue("你好世界")
        buffer.manualTick()

        XCTAssertFalse(released.isEmpty)
        XCTAssertLessThanOrEqual(released.count, 8)  // maxReleasePerTick default
    }

    func testEmptyBufferDoesNotCallOnRelease() {
        let buffer = StreamBuffer()
        var callCount = 0
        buffer.onRelease = { _ in callCount += 1 }

        buffer.manualTick()

        XCTAssertEqual(callCount, 0)
    }

    func testCharacterOrderPreservedAcrossMultipleEnqueues() {
        let buffer = StreamBuffer()
        var released = ""
        buffer.onRelease = { released += $0 }

        buffer.enqueue("ABC")
        buffer.enqueue("DEF")
        // Tick enough times to drain all 6 characters
        for _ in 0..<6 { buffer.manualTick() }

        XCTAssertTrue(released.hasPrefix("ABC"))
        XCTAssertTrue(released.contains("DEF"))
        // Verify exact order: ABCDEF (possibly with different chunking)
        XCTAssertEqual(released, "ABCDEF")
    }

    func testEnqueueSplitsIntoCharacters() {
        let buffer = StreamBuffer()
        buffer.enqueue("你好")

        // After enqueue, buffer should have 2 characters
        XCTAssertEqual(buffer.bufferedCharacterCount, 2)
    }

    func testTargetWaterLevelAcceleration() {
        // Default target=40, base=2, divisor=10, max=8
        // Enqueue 120 chars → excess=80, adjustment=8, charsToRelease=min(10,8)=8
        let buffer = StreamBuffer()
        let longText = String(repeating: "x", count: 120)
        buffer.enqueue(longText)

        var released = ""
        buffer.onRelease = { released += $0 }
        buffer.manualTick()

        XCTAssertEqual(released.count, 8)
    }

    func testTargetWaterLevelDeceleration() {
        // Enqueue 10 chars → excess=-30, adjustment=-3, charsToRelease=max(1,-1)=1
        let buffer = StreamBuffer()
        buffer.enqueue(String(repeating: "y", count: 10))

        var released = ""
        buffer.onRelease = { released += $0 }
        buffer.manualTick()

        XCTAssertEqual(released.count, 1)
    }

    func testAtTargetWaterLevelUsesBaseRelease() {
        // Enqueue exactly 40 chars → excess=0, adjustment=0, charsToRelease=2
        let buffer = StreamBuffer()
        buffer.enqueue(String(repeating: "z", count: 40))

        var released = ""
        buffer.onRelease = { released += $0 }
        buffer.manualTick()

        XCTAssertEqual(released.count, 2)
    }

    func testStartEnablesTimerTicking() async {
        let buffer = StreamBuffer(tickInterval: 0.01)
        buffer.enqueue(String(repeating: "a", count: 40))
        buffer.markFinished()

        var released = ""
        buffer.onRelease = { released += $0 }

        let finished = expectation(description: "buffer finished")
        buffer.onFinish = { finished.fulfill() }

        buffer.start()
        await fulfillment(of: [finished], timeout: 2.0)

        XCTAssertEqual(released.count, 40)
    }

    func testStopImmediatelyHaltsTicking() async {
        let buffer = StreamBuffer(tickInterval: 0.01)
        buffer.enqueue(String(repeating: "b", count: 200))

        var releaseCount = 0
        buffer.onRelease = { _ in releaseCount += 1 }

        buffer.start()
        try? await Task.sleep(nanoseconds: 50_000_000)  // 50ms ≈ 5 ticks
        buffer.stop()
        let countAfterStop = releaseCount

        try? await Task.sleep(nanoseconds: 100_000_000)  // another 100ms

        XCTAssertEqual(releaseCount, countAfterStop)
    }

    func testDrainAndFinishCallsOnFinish() async {
        let buffer = StreamBuffer(tickInterval: 0.01)
        buffer.enqueue("完")

        let finished = expectation(description: "buffer finished")
        buffer.onFinish = { finished.fulfill() }

        buffer.markFinished()
        buffer.start()
        await fulfillment(of: [finished], timeout: 2.0)

        XCTAssertTrue(buffer.bufferedCharacterCount == 0)
    }
}
