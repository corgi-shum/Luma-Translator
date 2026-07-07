import XCTest
@testable import LumaTranslatorOnboarding

@MainActor
private final class OnboardingModelBox {
    var model: OnboardingViewModel?
}

@MainActor
final class OnboardingViewModelTests: XCTestCase {
    @MainActor
    func testModelConfigurationCheckIsLazyUntilReadyContentRequestsIt() {
        var checkCount = 0
        let dependencies = OnboardingDependencies(
            isAccessibilityGranted: { true },
            requestAccessibility: {},
            openAccessibilitySettings: { true },
            shortcuts: .defaults,
            modelConfigurationNeedsAttention: {
                checkCount += 1
                return true
            },
            complete: { true },
            onPersistenceFailure: {},
            onComplete: { _ in }
        )

        let model = OnboardingViewModel(dependencies: dependencies)

        XCTAssertEqual(checkCount, 0)
        XCTAssertTrue(model.modelConfigurationNeedsAttention)
        XCTAssertEqual(checkCount, 1)
        XCTAssertTrue(model.modelConfigurationNeedsAttention)
        XCTAssertEqual(checkCount, 1)
    }

    func testDefaultShortcutsUseDocumentedValues() {
        XCTAssertEqual(
            OnboardingShortcuts.defaults,
            OnboardingShortcuts(
                translate: "⌥ Space",
                showHide: "⌥ T",
                retranslate: "⌥ R"
            )
        )
    }

    func testPermissionStateIsSendable() {
        requireSendable(OnboardingPermissionState.self)
    }

    func testInitialStateReflectsCurrentPermissionAndExposesConfiguration() {
        let shortcuts = OnboardingShortcuts(
            translate: "Translate",
            showHide: "Show",
            retranslate: "Again"
        )
        let model = makeModel(
            isGranted: { true },
            shortcuts: shortcuts,
            modelConfigurationNeedsAttention: { true }
        )

        XCTAssertEqual(model.step, .welcome)
        XCTAssertEqual(model.permissionState, .granted)
        XCTAssertEqual(model.shortcuts, shortcuts)
        XCTAssertTrue(model.modelConfigurationNeedsAttention)
        XCTAssertTrue(model.canContinue)
    }

    func testDeniedPermissionInitializesAsNotGranted() {
        let model = makeModel()

        XCTAssertEqual(model.permissionState, .notGranted)
    }

    func testEnteringPermissionStepRefreshesPermission() {
        var checks = 0
        let model = makeModel(isGranted: {
            checks += 1
            return checks > 1
        })

        XCTAssertEqual(checks, 1)
        model.continueForward()

        XCTAssertEqual(model.step, .accessibility)
        XCTAssertEqual(model.permissionState, .granted)
        XCTAssertEqual(checks, 2)
    }

    func testPermissionStepCannotAdvanceUntilGranted() {
        var granted = false
        let model = makeModel(isGranted: { granted })

        model.continueForward()
        XCTAssertEqual(model.step, .accessibility)
        XCTAssertFalse(model.canContinue)

        model.continueForward()
        XCTAssertEqual(model.step, .accessibility)

        granted = true
        model.refreshPermission()
        XCTAssertEqual(model.permissionState, .granted)
        XCTAssertTrue(model.canContinue)

        model.continueForward()
        XCTAssertEqual(model.step, .workflow)
    }

    func testOpeningSettingsRequestsPermissionBeforeOpeningAndWaits() {
        var calls: [String] = []
        let model = makeModel(
            requestAccessibility: { calls.append("request") },
            openPermissionSettings: {
                calls.append("open")
                return true
            }
        )

        model.openPermissionSettings()

        XCTAssertEqual(calls, ["request", "open"])
        XCTAssertEqual(model.permissionState, .waiting)
    }

    func testOpeningFailureShowsRetryState() {
        var requestCount = 0
        var openCount = 0
        let model = makeModel(
            requestAccessibility: { requestCount += 1 },
            openPermissionSettings: {
                openCount += 1
                return false
            }
        )

        model.openPermissionSettings()

        XCTAssertEqual(requestCount, 1)
        XCTAssertEqual(openCount, 1)
        XCTAssertEqual(model.permissionState, .openFailed)
    }

    func testOpeningSettingsImmediatelyRecognizesGrantedPermission() {
        var granted = false
        let model = makeModel(
            isGranted: { granted },
            requestAccessibility: { granted = true }
        )

        model.openPermissionSettings()

        XCTAssertEqual(model.permissionState, .granted)
    }

    func testRefreshPreservesWaitingAndOpenFailedWhileDenied() {
        let waitingModel = makeModel()
        waitingModel.openPermissionSettings()
        waitingModel.refreshPermission()
        XCTAssertEqual(waitingModel.permissionState, .waiting)

        let failedModel = makeModel(openPermissionSettings: { false })
        failedModel.openPermissionSettings()
        failedModel.refreshPermission()
        XCTAssertEqual(failedModel.permissionState, .openFailed)
    }

    func testRefreshTransitionsWaitingAndOpenFailedToGranted() {
        var waitingGranted = false
        let waitingModel = makeModel(isGranted: { waitingGranted })
        waitingModel.openPermissionSettings()
        waitingGranted = true
        waitingModel.refreshPermission()
        XCTAssertEqual(waitingModel.permissionState, .granted)

        var failedGranted = false
        let failedModel = makeModel(
            isGranted: { failedGranted },
            openPermissionSettings: { false }
        )
        failedModel.openPermissionSettings()
        failedGranted = true
        failedModel.refreshPermission()
        XCTAssertEqual(failedModel.permissionState, .granted)
    }

    func testBackAndForwardStayWithinBounds() {
        let model = makeModel(isGranted: { true })

        model.goBack()
        XCTAssertEqual(model.step, .welcome)

        model.continueForward()
        model.continueForward()
        model.continueForward()
        model.continueForward()
        XCTAssertEqual(model.step, .ready)

        model.goBack()
        model.goBack()
        model.goBack()
        model.goBack()
        XCTAssertEqual(model.step, .welcome)
    }

    func testCompletionCallsPersistenceAndAppDestinationOnce() {
        assertCompletion(destination: .app, persistenceResult: true)
    }

    func testCompletionCallsPersistenceAndModelsDestinationOnce() {
        assertCompletion(destination: .models, persistenceResult: true)
    }

    func testCompletionStillClosesSessionWhenPersistenceFails() {
        assertCompletion(destination: .models, persistenceResult: false)
    }

    func testPersistenceFailureReportsOnceAndStillCompletesOnce() {
        var persistenceFailureCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        let model = makeModel(
            isGranted: { true },
            complete: { false },
            onPersistenceFailure: { persistenceFailureCount += 1 },
            onComplete: { destinations.append($0) }
        )
        advanceToReady(model)

        model.finish(.models)

        XCTAssertEqual(persistenceFailureCount, 1)
        XCTAssertEqual(destinations, [.models])
    }

    func testPersistenceFailureReentryAndRepeatedFinishDoNotDuplicateEffects() {
        var persistenceCount = 0
        var persistenceFailureCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        let modelBox = OnboardingModelBox()
        let model = makeModel(
            isGranted: { true },
            complete: {
                persistenceCount += 1
                return false
            },
            onPersistenceFailure: {
                persistenceFailureCount += 1
                modelBox.model?.finish(.models)
            },
            onComplete: { destinations.append($0) }
        )
        modelBox.model = model
        advanceToReady(model)

        model.finish(.app)
        model.finish(.models)

        XCTAssertEqual(persistenceCount, 1)
        XCTAssertEqual(persistenceFailureCount, 1)
        XCTAssertEqual(destinations, [.app])
    }

    func testCompletionBeforeReadyHasNoEffects() {
        var completionCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        let model = makeModel(
            complete: {
                completionCount += 1
                return true
            },
            onComplete: { destinations.append($0) }
        )

        model.finish(.app)

        XCTAssertEqual(completionCount, 0)
        XCTAssertTrue(destinations.isEmpty)
    }

    func testRepeatedCompletionAtReadyHasAtMostOnceEffects() {
        var completionCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        let model = makeModel(
            isGranted: { true },
            complete: {
                completionCount += 1
                return true
            },
            onComplete: { destinations.append($0) }
        )
        advanceToReady(model)

        model.finish(.app)
        model.finish(.models)

        XCTAssertEqual(completionCount, 1)
        XCTAssertEqual(destinations, [.app])
    }

    func testSynchronousCompletionReentryHasAtMostOnceEffects() {
        var completionCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        var model: OnboardingViewModel!
        model = makeModel(
            isGranted: { true },
            complete: {
                completionCount += 1
                return true
            },
            onComplete: {
                destinations.append($0)
                model.finish(.models)
            }
        )
        advanceToReady(model)

        model.finish(.app)

        XCTAssertEqual(completionCount, 1)
        XCTAssertEqual(destinations, [.app])
    }

    func testNewModelAlwaysStartsAtWelcome() {
        let model = makeModel(isGranted: { true })
        model.continueForward()
        XCTAssertEqual(model.step, .accessibility)

        let restarted = makeModel(isGranted: { true })
        XCTAssertEqual(restarted.step, .welcome)
    }

    private func assertCompletion(
        destination: OnboardingCompletionDestination,
        persistenceResult: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var completionCount = 0
        var destinations: [OnboardingCompletionDestination] = []
        let model = makeModel(
            isGranted: { true },
            complete: {
                completionCount += 1
                return persistenceResult
            },
            onComplete: { destinations.append($0) }
        )
        advanceToReady(model)

        model.finish(destination)

        XCTAssertEqual(completionCount, 1, file: file, line: line)
        XCTAssertEqual(destinations, [destination], file: file, line: line)
    }

    private func advanceToReady(_ model: OnboardingViewModel) {
        model.continueForward()
        model.continueForward()
        model.continueForward()
    }

    private func requireSendable<T: Sendable>(_ type: T.Type) {}

    private func makeModel(
        isGranted: @escaping () -> Bool = { false },
        requestAccessibility: @escaping () -> Void = {},
        openPermissionSettings: @escaping () -> Bool = { true },
        shortcuts: OnboardingShortcuts = .defaults,
        modelConfigurationNeedsAttention: @escaping () -> Bool = { false },
        complete: @escaping () -> Bool = { true },
        onPersistenceFailure: @escaping @MainActor () -> Void = {},
        onComplete: @escaping (OnboardingCompletionDestination) -> Void = { _ in }
    ) -> OnboardingViewModel {
        OnboardingViewModel(
            dependencies: OnboardingDependencies(
                isAccessibilityGranted: isGranted,
                requestAccessibility: requestAccessibility,
                openAccessibilitySettings: openPermissionSettings,
                shortcuts: shortcuts,
                modelConfigurationNeedsAttention: modelConfigurationNeedsAttention,
                complete: complete,
                onPersistenceFailure: onPersistenceFailure,
                onComplete: onComplete
            )
        )
    }
}
