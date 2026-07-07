import SwiftUI

struct OnboardingStepContent: View {
    let model: OnboardingViewModel
    let language: String
    let configureModels: () -> Void

    var body: some View {
        Group {
            switch model.step {
            case .welcome:
                WelcomeStepView(language: language)
            case .accessibility:
                AccessibilityStepView(
                    permissionState: model.permissionState,
                    language: language,
                    openSettings: model.openPermissionSettings
                )
            case .workflow:
                WorkflowStepView(shortcuts: model.shortcuts, language: language)
            case .ready:
                ReadyStepView(
                    needsModelConfiguration: model.modelConfigurationNeedsAttention,
                    language: language,
                    configureModels: configureModels
                )
            }
        }
    }
}

extension View {
    func framedInstructionSurface() -> some View {
        background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(.separator.opacity(0.35), lineWidth: 0.5)
            }
    }
}
