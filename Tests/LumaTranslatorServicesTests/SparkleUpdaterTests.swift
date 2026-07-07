import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

@MainActor
final class SparkleUpdaterTests: XCTestCase {
    func testMissingConfigurationDoesNotConstructController() {
        assertUpdatesDisabled(infoDictionary: [:])
    }

    func testPartialConfigurationDoesNotConstructController() {
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "https://updates.example.com/appcast.xml"
        ])
        assertUpdatesDisabled(infoDictionary: [
            "SUPublicEDKey": "public-key"
        ])
    }

    func testNonHTTPSFeedDoesNotConstructController() {
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "http://updates.example.com/appcast.xml",
            "SUPublicEDKey": "public-key",
        ])
    }

    func testMalformedFeedDoesNotConstructController() {
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "https://[",
            "SUPublicEDKey": "public-key",
        ])
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "https:///appcast.xml",
            "SUPublicEDKey": "public-key",
        ])
    }

    func testEmptyConfigurationValuesDoNotConstructController() {
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "   ",
            "SUPublicEDKey": "public-key",
        ])
        assertUpdatesDisabled(infoDictionary: [
            "SUFeedURL": "https://updates.example.com/appcast.xml",
            "SUPublicEDKey": " \n ",
        ])
    }

    func testConfiguredInitializationConstructsAndStartsOnceAndCopiesReadiness() {
        let factory = TestUpdaterControllerFactory(
            controller: TestUpdaterController(
                canCheckForUpdates: false,
                canCheckForUpdatesAfterStart: true
            )
        )
        let sut = makeConfiguredUpdater(factory: factory)

        XCTAssertEqual(factory.callCount, 1)
        XCTAssertEqual(factory.controller.startCallCount, 1)
        XCTAssertTrue(sut.isUpdateCheckConfigured)
        XCTAssertTrue(sut.canCheckForUpdates)
    }

    func testConfiguredCheckForUpdatesDelegatesExactlyOnce() {
        let factory = TestUpdaterControllerFactory(
            controller: TestUpdaterController(canCheckForUpdates: false)
        )
        let sut = makeConfiguredUpdater(factory: factory)

        sut.checkForUpdates()

        XCTAssertEqual(factory.controller.checkForUpdatesCallCount, 1)
    }

    func testConfiguredReadinessStaysSynchronizedAcrossChanges() {
        let factory = TestUpdaterControllerFactory(
            controller: TestUpdaterController(canCheckForUpdates: false)
        )
        let sut = makeConfiguredUpdater(factory: factory)

        XCTAssertEqual(factory.controller.readinessObservationCount, 1)
        XCTAssertFalse(sut.canCheckForUpdates)

        factory.controller.setCanCheckForUpdates(true)
        XCTAssertTrue(sut.canCheckForUpdates)

        factory.controller.setCanCheckForUpdates(false)
        XCTAssertFalse(sut.canCheckForUpdates)
    }

    func testConfiguredAutomaticChecksStaySynchronizedAndCanBeChanged() {
        let factory = TestUpdaterControllerFactory(
            controller: TestUpdaterController(
                canCheckForUpdates: true,
                automaticallyChecksForUpdates: false
            )
        )
        let sut = makeConfiguredUpdater(factory: factory)

        XCTAssertFalse(sut.automaticallyChecksForUpdates)

        sut.setAutomaticallyChecksForUpdates(true)

        XCTAssertTrue(factory.controller.automaticallyChecksForUpdates)
        XCTAssertTrue(sut.automaticallyChecksForUpdates)

        factory.controller.setAutomaticallyChecksForUpdates(false)
        XCTAssertFalse(sut.automaticallyChecksForUpdates)
    }

    private func assertUpdatesDisabled(
        infoDictionary: [String: Any],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let factory = TestUpdaterControllerFactory(
            controller: TestUpdaterController(canCheckForUpdates: true)
        )
        let sut = SparkleUpdater(
            infoDictionary: infoDictionary,
            controllerFactory: factory.makeController
        )

        sut.checkForUpdates()

        XCTAssertEqual(factory.callCount, 0, file: file, line: line)
        XCTAssertEqual(factory.controller.startCallCount, 0, file: file, line: line)
        XCTAssertEqual(
            factory.controller.checkForUpdatesCallCount,
            0,
            file: file,
            line: line
        )
        XCTAssertFalse(sut.isUpdateCheckConfigured, file: file, line: line)
        XCTAssertFalse(sut.canCheckForUpdates, file: file, line: line)
        XCTAssertFalse(sut.automaticallyChecksForUpdates, file: file, line: line)
    }

    private func makeConfiguredUpdater(
        factory: TestUpdaterControllerFactory
    ) -> SparkleUpdater {
        SparkleUpdater(
            infoDictionary: [
                "SUFeedURL": "https://updates.example.com/appcast.xml",
                "SUPublicEDKey": " public-key ",
            ],
            controllerFactory: factory.makeController
        )
    }
}

@MainActor
private final class TestUpdaterControllerFactory {
    let controller: TestUpdaterController
    private(set) var callCount = 0

    init(controller: TestUpdaterController) {
        self.controller = controller
    }

    func makeController() -> any SparkleUpdaterControlling {
        callCount += 1
        return controller
    }
}

@MainActor
private final class TestUpdaterController: SparkleUpdaterControlling {
    private(set) var canCheckForUpdates: Bool
    private(set) var automaticallyChecksForUpdates: Bool
    private(set) var startCallCount = 0
    private(set) var checkForUpdatesCallCount = 0
    private(set) var readinessObservationCount = 0
    private let canCheckForUpdatesAfterStart: Bool
    private var readinessHandler: ((Bool) -> Void)?
    private var automaticChecksHandler: ((Bool) -> Void)?

    init(
        canCheckForUpdates: Bool,
        automaticallyChecksForUpdates: Bool = false,
        canCheckForUpdatesAfterStart: Bool? = nil
    ) {
        self.canCheckForUpdates = canCheckForUpdates
        self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
        self.canCheckForUpdatesAfterStart =
            canCheckForUpdatesAfterStart
            ?? canCheckForUpdates
    }

    func start() {
        startCallCount += 1
        canCheckForUpdates = canCheckForUpdatesAfterStart
    }

    func checkForUpdates() {
        checkForUpdatesCallCount += 1
    }

    func observeCanCheckForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void {
        readinessObservationCount += 1
        readinessHandler = handler
        handler(canCheckForUpdates)
        return { [weak self] in
            self?.readinessHandler = nil
        }
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        automaticallyChecksForUpdates = enabled
        automaticChecksHandler?(enabled)
    }

    func observeAutomaticallyChecksForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void {
        automaticChecksHandler = handler
        handler(automaticallyChecksForUpdates)
        return { [weak self] in
            self?.automaticChecksHandler = nil
        }
    }

    func setCanCheckForUpdates(_ canCheckForUpdates: Bool) {
        self.canCheckForUpdates = canCheckForUpdates
        readinessHandler?(canCheckForUpdates)
    }
}
