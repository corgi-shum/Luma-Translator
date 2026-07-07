import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

enum PrivacyHistoryDeletion {
    static func confirm(
        deleteAll: () throws -> Void,
        setSavingEnabled: (Bool) -> Void
    ) -> String? {
        do {
            try deleteAll()
            setSavingEnabled(false)
            return nil
        } catch {
            return AppLocalization.string(
                "settings.privacy.deleteHistory.error",
                defaultValue: "History could not be deleted. Please try again."
            )
        }
    }
}

struct PrivacySettingsView: View {
    @Environment(HistoryStore.self) private var historyStore
    @AppStorage(SettingsStore.Keys.saveHistory) private var saveHistory = SettingsStore.Defaults.saveHistory
    @AppStorage(SettingsStore.Keys.enhancedTextCapture) private var enhancedTextCapture = SettingsStore.Defaults
        .enhancedTextCapture

    @State private var showDeleteConfirmation = false
    @State private var deletionError: String?

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.privacy.title")) {
            SettingsSection(title: AppLocalization.string("settings.privacy.textCapture")) {
                SettingsRow(
                    AppLocalization.string("settings.privacy.enhancedTextCapture"),
                    description: AppLocalization.string("settings.privacy.enhancedTextCapture.description")
                ) {
                    Toggle("", isOn: $enhancedTextCapture)
                        .labelsHidden()
                }
            }

            SettingsSection(title: AppLocalization.string("settings.privacy.localData")) {
                SettingsRow(
                    AppLocalization.string("settings.privacy.saveHistory"),
                    description: AppLocalization.string("settings.privacy.saveHistory.description")
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { saveHistory },
                            set: { newValue in
                                if !newValue {
                                    showDeleteConfirmation = true
                                } else {
                                    saveHistory = true
                                    historyStore.isEnabled = true
                                }
                            }
                        )
                    )
                    .labelsHidden()
                }

                SettingsDivider()

                SettingsRow(
                    AppLocalization.string("settings.privacy.historyDetails"),
                    description: AppLocalization.string("settings.privacy.historyDetails.description")
                ) {
                    Button(AppLocalization.string("settings.privacy.historyDetails.view")) {
                        NotificationCenter.default.post(name: .openHistoryWindow, object: nil)
                    }
                }
            }
        }
        .onAppear {
            historyStore.isEnabled = saveHistory
        }
        .onChange(of: saveHistory) {
            historyStore.isEnabled = saveHistory
        }
        .alert(AppLocalization.string("settings.privacy.deleteHistory.title"), isPresented: $showDeleteConfirmation) {
            Button(AppLocalization.string("settings.privacy.deleteHistory.cancel"), role: .cancel) {
                saveHistory = true
            }
            Button(AppLocalization.string("settings.privacy.deleteHistory.delete"), role: .destructive) {
                deletionError = PrivacyHistoryDeletion.confirm(
                    deleteAll: { try historyStore.deleteAll() },
                    setSavingEnabled: {
                        saveHistory = $0
                        historyStore.isEnabled = $0
                    }
                )
            }
        } message: {
            Text(AppLocalization.string("settings.privacy.deleteHistory.message"))
        }
        .alert(
            AppLocalization.string(
                "settings.privacy.deleteHistory.error.title",
                defaultValue: "Couldn’t Delete History"
            ),
            isPresented: Binding(
                get: { deletionError != nil },
                set: { if !$0 { deletionError = nil } }
            )
        ) {
            Button(AppLocalization.string("operationError.action.close")) {
                deletionError = nil
            }
        } message: {
            Text(deletionError ?? "")
        }
    }
}
