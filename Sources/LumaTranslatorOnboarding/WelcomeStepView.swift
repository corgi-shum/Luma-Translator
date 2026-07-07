import SwiftUI

struct WelcomeStepView: View {
    let language: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "character.book.closed.fill")
                .font(.system(size: 40, weight: .medium))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            Text(localized("onboarding.welcome.title"))
                .font(.title2.weight(.semibold))

            Text(localized("onboarding.welcome.body"))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Label(localized("onboarding.welcome.duration"), systemImage: "clock")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .frame(maxWidth: 430, alignment: .leading)
    }

    private func localized(_ key: String) -> String {
        OnboardingLocalization.string(key, language: language)
    }
}
