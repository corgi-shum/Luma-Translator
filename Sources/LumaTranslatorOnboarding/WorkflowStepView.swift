import SwiftUI

struct WorkflowStepView: View {
    let shortcuts: OnboardingShortcuts
    let language: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(localized("onboarding.workflow.title"))
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 14) {
                instruction(1, text: localized("onboarding.workflow.select"))
                instruction(
                    2,
                    text: localized("onboarding.workflow.translate"),
                    shortcut: shortcuts.translate
                )
                instruction(3, text: localized("onboarding.workflow.result"))
            }
            .padding(16)
            .framedInstructionSurface()

            VStack(alignment: .leading, spacing: 10) {
                shortcutRow(shortcuts.showHide, "onboarding.workflow.showHide")
                shortcutRow(shortcuts.retranslate, "onboarding.workflow.retranslate")
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: 480, alignment: .leading)
    }

    private func instruction(
        _ number: Int,
        text: String,
        shortcut: String? = nil
    ) -> some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text(text)

            Spacer(minLength: 12)

            if let shortcut {
                ShortcutKeyCap(shortcut: shortcut)
            }
        }
        .frame(minHeight: 30)
    }

    private func shortcutRow(_ shortcut: String, _ key: String) -> some View {
        HStack(spacing: 12) {
            ShortcutKeyCap(shortcut: shortcut)
            Text(localized(key))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func localized(_ key: String) -> String {
        OnboardingLocalization.string(key, language: language)
    }
}

private struct ShortcutKeyCap: View {
    let shortcut: String

    var body: some View {
        Text(shortcut)
            .font(.system(.body, design: .rounded).weight(.medium))
            .monospacedDigit()
            .padding(.horizontal, 10)
            .frame(minWidth: 76, minHeight: 30)
            .background(.background, in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.separator, lineWidth: 0.5)
            }
    }
}
