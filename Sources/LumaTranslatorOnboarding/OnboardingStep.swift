public enum OnboardingStep: Int, CaseIterable, Sendable {
    case welcome
    case accessibility
    case workflow
    case ready

    public var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }

    public var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }
}
