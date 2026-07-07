import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

struct GeneralSettingsView: View {
    @Environment(LanguageManager.self) private var languageManager
    @Environment(LoginItemManager.self) private var loginItemManager
    @Environment(IgnoredAppsManager.self) private var ignoredAppsManager
    @AppStorage(SettingsStore.Keys.afterTranslationBehavior) private var afterTranslationBehavior = SettingsStore
        .Defaults.afterTranslationBehavior

    @State private var loginError: String?
    @State private var showLoginError = false

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.general.title")) {
            SettingsSection(title: AppLocalization.string("settings.general.appLanguage")) {
                SettingsRow(AppLocalization.string("settings.general.appLanguage.label")) {
                    Picker(
                        "",
                        selection: Binding(
                            get: { languageManager.appLanguage },
                            set: { languageManager.setLanguage($0) }
                        )
                    ) {
                        Text(AppLocalization.string("settings.general.appLanguage.followSystem")).tag("")
                        Text("English").tag("en")
                        Text("简体中文").tag("zh-Hans")
                    }
                    .labelsHidden()
                    .frame(width: 170)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.general.app")) {
                SettingsRow(
                    AppLocalization.string("settings.general.launchAtLogin"),
                    description: AppLocalization.string("settings.general.launchAtLogin.description")
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { loginItemManager.isEnabled },
                            set: { _ in
                                do {
                                    try loginItemManager.toggle()
                                } catch {
                                    loginError = error.localizedDescription
                                    showLoginError = true
                                }
                            }
                        )
                    )
                    .labelsHidden()
                }
            }

            SettingsSection(title: AppLocalization.string("settings.general.translationDefaults")) {
                SettingsRow(
                    AppLocalization.string("settings.general.afterTranslation"),
                    description: AppLocalization.string("settings.general.afterTranslation.description")
                ) {
                    Picker("", selection: $afterTranslationBehavior) {
                        Text(AppLocalization.string("settings.general.afterTranslation.keepVisible")).tag(
                            "Keep result visible")
                        Text(AppLocalization.string("settings.general.afterTranslation.hideAfterCopy")).tag(
                            "Hide after copy")
                    }
                    .labelsHidden()
                    .frame(width: 180)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.general.ignoredApps")) {
                if ignoredAppsManager.ignoredBundleIDs.isEmpty {
                    SettingsRow(
                        AppLocalization.string("settings.general.ignoreList"),
                        description: AppLocalization.string("settings.general.ignoreList.empty")
                    ) {
                        addAppButton
                    }
                } else {
                    ForEach(ignoredAppsManager.ignoredBundleIDs, id: \.self) { bundleID in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appName(for: bundleID))
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Text(bundleID)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                ignoredAppsManager.remove(bundleID: bundleID)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }

                    SettingsDivider()

                    SettingsRow(AppLocalization.string("settings.general.addApp")) {
                        addAppButton
                    }
                }
            }
        }
        .alert(AppLocalization.string("settings.general.loginError.title"), isPresented: $showLoginError) {
            Button(AppLocalization.string("action.ok")) {}
        } message: {
            Text(loginError ?? AppLocalization.string("settings.general.loginError.unknown"))
        }
    }

    private var addAppButton: some View {
        Button(AppLocalization.string("settings.general.addApp.button")) {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.application]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            if panel.runModal() == .OK, let url = panel.url {
                if let bundle = Bundle(url: url),
                    let bundleID = bundle.bundleIdentifier
                {
                    ignoredAppsManager.add(bundleID: bundleID)
                }
            }
        }
    }

    private func appName(for bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return bundleID
    }
}
