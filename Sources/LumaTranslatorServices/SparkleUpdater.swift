import Foundation
import Observation
import Sparkle

@MainActor
protocol SparkleUpdaterControlling: AnyObject {
    var canCheckForUpdates: Bool { get }
    var automaticallyChecksForUpdates: Bool { get }

    func start()
    func checkForUpdates()
    func setAutomaticallyChecksForUpdates(_ enabled: Bool)
    func observeCanCheckForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void
    func observeAutomaticallyChecksForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void
}

extension SPUStandardUpdaterController: SparkleUpdaterControlling {
    var canCheckForUpdates: Bool {
        updater.canCheckForUpdates
    }

    var automaticallyChecksForUpdates: Bool {
        updater.automaticallyChecksForUpdates
    }

    func start() {
        startUpdater()
    }

    func checkForUpdates() {
        checkForUpdates(nil)
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        updater.automaticallyChecksForUpdates = enabled
    }

    func observeCanCheckForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void {
        let observation = updater.observe(
            \.canCheckForUpdates,
            options: [.initial, .new]
        ) { _, change in
            guard let canCheckForUpdates = change.newValue else {
                return
            }
            // Sparkle marks SPUUpdater NS_SWIFT_UI_ACTOR and requires main-thread
            // use, so its KVO notifications are delivered on the main actor.
            MainActor.assumeIsolated {
                handler(canCheckForUpdates)
            }
        }
        return {
            observation.invalidate()
        }
    }

    func observeAutomaticallyChecksForUpdates(
        _ handler: @escaping @MainActor (Bool) -> Void
    ) -> @MainActor () -> Void {
        let observation = updater.observe(
            \.automaticallyChecksForUpdates,
            options: [.initial, .new]
        ) { _, change in
            guard let enabled = change.newValue else {
                return
            }
            MainActor.assumeIsolated {
                handler(enabled)
            }
        }
        return {
            observation.invalidate()
        }
    }
}

@Observable
@MainActor
public final class SparkleUpdater: @unchecked Sendable {
    public private(set) var canCheckForUpdates = false
    public private(set) var automaticallyChecksForUpdates = false
    public let isUpdateCheckConfigured: Bool

    private let updaterController: (any SparkleUpdaterControlling)?
    private var cancelReadinessObservation: (@MainActor () -> Void)?
    private var cancelAutomaticChecksObservation: (@MainActor () -> Void)?

    public convenience init() {
        self.init(
            infoDictionary: Bundle.main.infoDictionary ?? [:],
            controllerFactory: {
                SPUStandardUpdaterController(
                    startingUpdater: false,
                    updaterDelegate: nil,
                    userDriverDelegate: nil
                )
            }
        )
    }

    init(
        infoDictionary: [String: Any],
        controllerFactory: () -> any SparkleUpdaterControlling
    ) {
        guard Self.hasValidUpdateConfiguration(infoDictionary) else {
            isUpdateCheckConfigured = false
            updaterController = nil
            return
        }

        isUpdateCheckConfigured = true
        let updaterController = controllerFactory()
        self.updaterController = updaterController
        start()
    }

    private static func hasValidUpdateConfiguration(
        _ infoDictionary: [String: Any]
    ) -> Bool {
        guard
            let rawFeedURL = infoDictionary["SUFeedURL"] as? String,
            let publicKey = infoDictionary["SUPublicEDKey"] as? String,
            !publicKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return false
        }

        let feedURLString = rawFeedURL.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard
            !feedURLString.isEmpty,
            let feedURL = URL(string: feedURLString),
            feedURL.scheme?.lowercased() == "https",
            let host = feedURL.host,
            !host.isEmpty
        else {
            return false
        }

        return true
    }

    private func start() {
        guard let updaterController else {
            return
        }

        updaterController.start()
        canCheckForUpdates = updaterController.canCheckForUpdates
        cancelReadinessObservation = updaterController.observeCanCheckForUpdates {
            [weak self] canCheckForUpdates in
            self?.canCheckForUpdates = canCheckForUpdates
        }
        cancelAutomaticChecksObservation =
            updaterController.observeAutomaticallyChecksForUpdates {
                [weak self] enabled in
                self?.automaticallyChecksForUpdates = enabled
            }
    }

    public func checkForUpdates() {
        updaterController?.checkForUpdates()
    }

    public func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        updaterController?.setAutomaticallyChecksForUpdates(enabled)
    }
}
