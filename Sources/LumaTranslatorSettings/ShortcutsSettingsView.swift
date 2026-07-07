import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

struct ShortcutsSettingsView: View {
    @Environment(ShortcutManager.self) private var shortcutManager

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.shortcuts.title")) {
            if !ShortcutManager.isAccessibilityGranted() {
                SettingsSection(title: AppLocalization.string("settings.shortcuts.permissionRequired")) {
                    SettingsRow(
                        AppLocalization.string("settings.shortcuts.accessibility"),
                        description: AppLocalization.string("settings.shortcuts.accessibility.description")
                    ) {
                        Button(AppLocalization.string("settings.shortcuts.grantPermission")) {
                            ShortcutManager.promptAccessibility()
                        }
                    }
                }
            }

            SettingsSection(title: AppLocalization.string("settings.shortcuts.keyboard")) {
                ShortcutRecorderRow(
                    title: AppLocalization.string("settings.shortcuts.globalTranslate"),
                    slot: .globalTranslate,
                    shortcutManager: shortcutManager
                )
                SettingsDivider()
                ShortcutRecorderRow(
                    title: AppLocalization.string("settings.shortcuts.showHide"),
                    slot: .showHide,
                    shortcutManager: shortcutManager
                )
                SettingsDivider()
                ShortcutRecorderRow(
                    title: AppLocalization.string("settings.shortcuts.retranslate"),
                    slot: .retranslate,
                    shortcutManager: shortcutManager
                )
            }
        }
    }
}

private struct ShortcutRecorderRow: View {
    let title: String
    let slot: ShortcutManager.ShortcutSlot
    let shortcutManager: ShortcutManager

    var body: some View {
        SettingsRow(title, description: descriptionText) {
            Button(action: toggleRecording) {
                Text(buttonTitle)
                    .frame(width: 120)
            }
            .buttonStyle(.bordered)
        }
    }

    private var isRecordingThisSlot: Bool {
        shortcutManager.isRecording && shortcutManager.isRecordingSlot(slot)
    }

    private var buttonTitle: String {
        if isRecordingThisSlot {
            return AppLocalization.string("settings.shortcuts.recording.pressShortcut")
        }
        return shortcutManager.shortcut(for: slot)?.displayString
            ?? AppLocalization.string("settings.shortcuts.recording.notSet")
    }

    private var descriptionText: String {
        if isRecordingThisSlot {
            return AppLocalization.string("settings.shortcuts.recording.pressKeyCombo")
        }
        if shortcutManager.shortcut(for: slot) == nil {
            return AppLocalization.string("settings.shortcuts.recording.clickToRecord")
        }
        return AppLocalization.string("settings.shortcuts.recording.clickToChange")
    }

    private func toggleRecording() {
        if isRecordingThisSlot {
            shortcutManager.cancelRecording()
        } else if shortcutManager.isRecording {
            shortcutManager.cancelRecording()
            shortcutManager.startRecording(for: slot)
        } else {
            shortcutManager.startRecording(for: slot)
        }
    }
}
