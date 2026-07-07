import SwiftUI

struct OnboardingStepRail: View {
    let currentStep: OnboardingStep
    let language: String

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Label(
                OnboardingLocalization.string("onboarding.productName", language: language),
                systemImage: "character.book.closed"
            )
            .font(.headline)

            VStack(alignment: .leading, spacing: 18) {
                ForEach(OnboardingStep.allCases, id: \.rawValue) { step in
                    stepRow(step)
                }
            }

            Spacer()
        }
        .padding(28)
        .frame(width: 190)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
    }

    private func stepRow(_ step: OnboardingStep) -> some View {
        let state = state(for: step)
        let title = localizedTitle(for: step)

        return HStack(spacing: 10) {
            Image(systemName: state.symbol)
                .foregroundStyle(state.color)
                .frame(width: 16)
                .accessibilityHidden(true)

            Text(title)
                .font(.callout.weight(state == .current ? .semibold : .regular))
                .foregroundStyle(state == .future ? .secondary : .primary)
                .lineLimit(2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(title: title, state: state))
    }

    private func state(for step: OnboardingStep) -> RailStepState {
        if step.rawValue < currentStep.rawValue {
            return .completed
        }
        if step == currentStep {
            return .current
        }
        return .future
    }

    private func localizedTitle(for step: OnboardingStep) -> String {
        let key: String
        switch step {
        case .welcome:
            key = "onboarding.step.welcome"
        case .accessibility:
            key = "onboarding.step.accessibility"
        case .workflow:
            key = "onboarding.step.workflow"
        case .ready:
            key = "onboarding.step.ready"
        }
        return OnboardingLocalization.string(key, language: language)
    }

    private func accessibilityLabel(title: String, state: RailStepState) -> String {
        guard state != .future else { return title }
        let key =
            state == .current
            ? "onboarding.step.status.current"
            : "onboarding.step.status.completed"
        let status = OnboardingLocalization.string(key, language: language)
        return "\(title), \(status)"
    }
}

private enum RailStepState {
    case completed
    case current
    case future

    var symbol: String {
        switch self {
        case .completed:
            "checkmark.circle.fill"
        case .current:
            "circle.inset.filled"
        case .future:
            "circle"
        }
    }

    var color: Color {
        switch self {
        case .completed:
            .green
        case .current:
            .accentColor
        case .future:
            .secondary
        }
    }
}
