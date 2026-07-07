import SwiftUI
import LumaTranslatorCore

struct LanguagesSettingsView: View {
    @AppStorage(SettingsStore.Keys.sourceLanguage) private var sourceLanguage = SettingsStore.Defaults.sourceLanguage
    @AppStorage(SettingsStore.Keys.primaryTargetLanguage) private var primaryTargetLanguage = SettingsStore.Defaults
        .primaryTargetLanguage
    @AppStorage(SettingsStore.Keys.secondaryTargetLanguage) private var secondaryTargetLanguage = SettingsStore.Defaults
        .secondaryTargetLanguage
    @AppStorage(SettingsStore.Keys.preserveTerms) private var preserveTerms = SettingsStore.Defaults.preserveTerms

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.languages.title")) {
            SettingsSection(title: AppLocalization.string("settings.languages.languageDetection")) {
                SettingsRow(AppLocalization.string("settings.languages.sourceLanguage")) {
                    Picker("", selection: $sourceLanguage) {
                        ForEach(TranslationLanguage.allCases, id: \.self) { lang in
                            Text(lang.displayName).tag(lang.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.languages.targets")) {
                SettingsRow(AppLocalization.string("settings.languages.primaryTarget")) {
                    Picker("", selection: $primaryTargetLanguage) {
                        Text(AppLocalization.string("language.chinese", defaultValue: "Chinese")).tag("Chinese")
                        Text(AppLocalization.string("language.english", defaultValue: "English")).tag("English")
                        Text(AppLocalization.string("language.japanese", defaultValue: "Japanese")).tag("Japanese")
                        Text(AppLocalization.string("language.korean", defaultValue: "Korean")).tag("Korean")
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                SettingsDivider()

                SettingsRow(AppLocalization.string("settings.languages.secondaryTarget")) {
                    Picker("", selection: $secondaryTargetLanguage) {
                        Text(AppLocalization.string("language.english", defaultValue: "English")).tag("English")
                        Text(AppLocalization.string("language.chinese", defaultValue: "Chinese")).tag("Chinese")
                        Text(AppLocalization.string("language.japanese", defaultValue: "Japanese")).tag("Japanese")
                        Text(AppLocalization.string("language.korean", defaultValue: "Korean")).tag("Korean")
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.languages.terminology")) {
                SettingsRow(
                    AppLocalization.string("settings.languages.preserveTerms"),
                    description: AppLocalization.string("settings.languages.preserveTerms.description")
                ) {
                    Toggle("", isOn: $preserveTerms)
                        .labelsHidden()
                }
            }
        }
    }
}
