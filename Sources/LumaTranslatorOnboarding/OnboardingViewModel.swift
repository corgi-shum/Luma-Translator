import Observation

public enum OnboardingPermissionState: Equatable, Sendable {
    case notGranted
    case waiting
    case granted
    case openFailed
}

@MainActor
@Observable
public final class OnboardingViewModel {
    public private(set) var step: OnboardingStep = .welcome
    public private(set) var permissionState: OnboardingPermissionState
    public var shortcuts: OnboardingShortcuts {
        dependencies.shortcuts
    }
    public var modelConfigurationNeedsAttention: Bool {
        if let cachedModelConfigurationNeedsAttention {
            return cachedModelConfigurationNeedsAttention
        }

        let result = dependencies.modelConfigurationNeedsAttention()
        cachedModelConfigurationNeedsAttention = result
        return result
    }

    private let dependencies: OnboardingDependencies
    @ObservationIgnored
    private var cachedModelConfigurationNeedsAttention: Bool?
    private var isCompleted = false

    public init(dependencies: OnboardingDependencies) {
        self.dependencies = dependencies
        permissionState = dependencies.isAccessibilityGranted() ? .granted : .notGranted
    }

    public var canContinue: Bool {
        step != .accessibility || permissionState == .granted
    }

    public func continueForward() {
        guard canContinue, let next = step.next else { return }
        step = next

        if next == .accessibility {
            refreshPermission()
        }
    }

    public func goBack() {
        guard let previous = step.previous else { return }
        step = previous
    }

    public func openPermissionSettings() {
        dependencies.requestAccessibility()
        permissionState = dependencies.openAccessibilitySettings() ? .waiting : .openFailed
        refreshPermission()
    }

    public func refreshPermission() {
        if dependencies.isAccessibilityGranted() {
            permissionState = .granted
        } else if permissionState != .waiting && permissionState != .openFailed {
            permissionState = .notGranted
        }
    }

    public func finish(_ destination: OnboardingCompletionDestination) {
        guard step == .ready, !isCompleted else { return }
        isCompleted = true
        if !dependencies.complete() {
            dependencies.onPersistenceFailure()
        }
        dependencies.onComplete(destination)
    }
}
