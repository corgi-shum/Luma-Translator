import SwiftUI
import LumaTranslatorCore

struct TranslationSettingsView: View {
    @AppStorage(SettingsStore.Keys.resultDisplayPosition) private var resultDisplayPosition = SettingsStore.Defaults
        .resultDisplayPosition
    @AppStorage(SettingsStore.Keys.showOriginalText) private var showOriginalText = SettingsStore.Defaults
        .showOriginalText
    @AppStorage(SettingsStore.Keys.automaticallyCopyTranslation) private var automaticallyCopyTranslation =
        SettingsStore.Defaults.automaticallyCopyTranslation
    @AppStorage(SettingsStore.Keys.translationSystemPrompt) private var systemPrompt = SettingsStore.Defaults
        .translationSystemPrompt
    @State private var isSystemPromptExpanded = false

    private var trimmedSystemPrompt: String {
        systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var systemPromptStatusText: String {
        if trimmedSystemPrompt.isEmpty {
            return AppLocalization.string("settings.translation.systemPrompt.status.blank")
        }
        if systemPrompt == SettingsStore.Defaults.translationSystemPrompt {
            return AppLocalization.string("settings.translation.systemPrompt.status.default")
        }
        return AppLocalization.string("settings.translation.systemPrompt.status.custom")
    }

    private var systemPromptCharacterCountText: String {
        AppLocalization.format("settings.translation.systemPrompt.characters", systemPrompt.count)
    }

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.translation.title")) {
            SettingsSection(title: AppLocalization.string("settings.translation.resultWindow")) {
                SettingsRow(AppLocalization.string("settings.translation.displayPosition")) {
                    Picker("", selection: $resultDisplayPosition) {
                        Text(AppLocalization.string("settings.translation.displayPosition.nearCursor")).tag(
                            "Near cursor")
                        Text(AppLocalization.string("settings.translation.displayPosition.menuBar")).tag("Menu bar")
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.translation.content")) {
                SettingsRow(AppLocalization.string("settings.translation.showOriginal")) {
                    Toggle("", isOn: $showOriginalText)
                        .labelsHidden()
                }

                SettingsDivider()

                SettingsRow(AppLocalization.string("settings.translation.autoCopy")) {
                    Toggle("", isOn: $automaticallyCopyTranslation)
                        .labelsHidden()
                }
            }

            SettingsSection(title: AppLocalization.string("settings.translation.advancedBehavior")) {
                VStack(alignment: .leading, spacing: 0) {
                    SettingsRow(
                        AppLocalization.string("settings.translation.systemPrompt"),
                        description: AppLocalization.string("settings.translation.systemPrompt.description")
                    ) {
                        Button {
                            withAnimation(.snappy(duration: 0.18)) {
                                isSystemPromptExpanded.toggle()
                            }
                        } label: {
                            Text(
                                AppLocalization.string(
                                    isSystemPromptExpanded
                                        ? "settings.translation.systemPrompt.done"
                                        : "settings.translation.systemPrompt.edit"))
                        }
                    }

                    if isSystemPromptExpanded {
                        SettingsDivider()

                        VStack(alignment: .leading, spacing: 10) {
                            TextEditor(text: $systemPrompt)
                                .font(.body.monospaced())
                                .accessibilityLabel(AppLocalization.string("settings.translation.systemPrompt"))
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 150)
                                .padding(8)
                                .background(
                                    .background.opacity(0.65), in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(.separator.opacity(0.35), lineWidth: 0.5)
                                }

                            HStack(spacing: 10) {
                                InlineStatusText(text: systemPromptStatusText)

                                Text("•")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)

                                InlineStatusText(text: systemPromptCharacterCountText)

                                Spacer()

                                Button(AppLocalization.string("settings.translation.systemPrompt.restoreDefault")) {
                                    systemPrompt = SettingsStore.Defaults.translationSystemPrompt
                                }
                                .disabled(systemPrompt == SettingsStore.Defaults.translationSystemPrompt)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
        }
    }
}
