import SwiftUI

public struct OnboardingView: View {
    @State private var model: OnboardingViewModel
    @State private var didComplete = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let language: String
    private let onDismissWithoutCompletion: () -> Void

    public init(
        dependencies: OnboardingDependencies,
        language: String,
        onDismissWithoutCompletion: @escaping () -> Void
    ) {
        _model = State(initialValue: OnboardingViewModel(dependencies: dependencies))
        self.language = language
        self.onDismissWithoutCompletion = onDismissWithoutCompletion
    }

    public var body: some View {
        HStack(spacing: 0) {
            OnboardingStepRail(currentStep: model.step, language: language)

            VStack(spacing: 0) {
                ScrollView(.vertical) {
                    OnboardingStepContent(
                        model: model,
                        language: language,
                        configureModels: { complete(.models) }
                    )
                    .id(model.step)
                    .transition(reduceMotion ? .identity : .opacity)
                    .frame(maxWidth: .infinity, minHeight: 340, alignment: .topLeading)
                    .padding(36)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()
                footer
                    .padding(.horizontal, 28)
                    .frame(height: 68)
            }
        }
        .frame(width: 760, height: 520)
        .task(id: model.step) {
            guard model.step == .accessibility else { return }
            while !Task.isCancelled && model.permissionState != .granted {
                model.refreshPermission()
                try? await Task.sleep(for: .milliseconds(750))
            }
        }
        .onDisappear {
            if !didComplete {
                onDismissWithoutCompletion()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var footer: some View {
        HStack {
            if model.step != .welcome {
                Button(localized("onboarding.action.back")) {
                    changeStep(model.goBack)
                }
            }

            Spacer()

            Button(primaryActionTitle, action: primaryAction)
                .buttonStyle(.borderedProminent)
                .disabled(!primaryActionEnabled)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var primaryActionTitle: String {
        model.step == .ready
            ? localized("onboarding.action.start")
            : localized("onboarding.action.continue")
    }

    private var primaryActionEnabled: Bool {
        model.step == .ready || model.canContinue
    }

    private func primaryAction() {
        if model.step == .ready {
            complete(.app)
        } else {
            changeStep(model.continueForward)
        }
    }

    private func changeStep(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.easeInOut(duration: 0.16), action)
        }
    }

    private func complete(_ destination: OnboardingCompletionDestination) {
        guard model.step == .ready, !didComplete else { return }
        didComplete = true
        model.finish(destination)
    }

    private func localized(_ key: String) -> String {
        OnboardingLocalization.string(key, language: language)
    }
}
