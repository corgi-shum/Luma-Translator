public struct OnboardingShortcuts: Equatable, Sendable {
    public let translate: String
    public let showHide: String
    public let retranslate: String

    public static let defaults = Self(
        translate: "⌥ Space",
        showHide: "⌥ T",
        retranslate: "⌥ R"
    )

    public init(translate: String, showHide: String, retranslate: String) {
        self.translate = translate
        self.showHide = showHide
        self.retranslate = retranslate
    }
}

public enum OnboardingCompletionDestination: Equatable, Sendable {
    case app
    case models
}

@MainActor
public struct OnboardingDependencies {
    public let isAccessibilityGranted: () -> Bool
    public let requestAccessibility: () -> Void
    public let openAccessibilitySettings: () -> Bool
    public let shortcuts: OnboardingShortcuts
    public let modelConfigurationNeedsAttention: () -> Bool
    public let complete: () -> Bool
    public let onPersistenceFailure: @MainActor () -> Void
    public let onComplete: (OnboardingCompletionDestination) -> Void

    public init(
        isAccessibilityGranted: @escaping () -> Bool,
        requestAccessibility: @escaping () -> Void,
        openAccessibilitySettings: @escaping () -> Bool,
        shortcuts: OnboardingShortcuts,
        modelConfigurationNeedsAttention: @escaping () -> Bool,
        complete: @escaping () -> Bool,
        onPersistenceFailure: @escaping @MainActor () -> Void,
        onComplete: @escaping (OnboardingCompletionDestination) -> Void
    ) {
        self.isAccessibilityGranted = isAccessibilityGranted
        self.requestAccessibility = requestAccessibility
        self.openAccessibilitySettings = openAccessibilitySettings
        self.shortcuts = shortcuts
        self.modelConfigurationNeedsAttention = modelConfigurationNeedsAttention
        self.complete = complete
        self.onPersistenceFailure = onPersistenceFailure
        self.onComplete = onComplete
    }
}
