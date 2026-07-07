import SwiftUI

struct ReadyStepView: View {
    let needsModelConfiguration: Bool
    let language: String
    let configureModels: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.green)
                .accessibilityHidden(true)

            Text(localized("onboarding.ready.title"))
                .font(.title2.weight(.semibold))

            Label(localized("onboarding.ready.body"), systemImage: "menubar.rectangle")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(localized("onboarding.action.configureModels"), action: configureModels)

            if needsModelConfiguration {
                Label(
                    localized("onboarding.ready.modelWarning"),
                    systemImage: "key.horizontal"
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 450, alignment: .leading)
    }

    private func localized(_ key: String) -> String {
        OnboardingLocalization.string(key, language: language)
    }
}
