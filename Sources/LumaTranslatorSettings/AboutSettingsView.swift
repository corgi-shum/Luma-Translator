import SwiftUI
import AppKit
import LumaTranslatorCore
import LumaTranslatorServices

struct AboutSettingsView: View {
    @Environment(SparkleUpdater.self) private var sparkleUpdater

    private let metadata = AboutAppMetadata()

    private static let githubURL = URL(string: "https://github.com/DongqiShen/Luma-Translator")!
    private static let feedbackURL = URL(string: "https://github.com/DongqiShen/Luma-Translator/issues")!

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.about.title")) {
            VStack(spacing: 14) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 80, height: 80)
                    .accessibilityHidden(true)

                VStack(spacing: 4) {
                    Text(metadata.displayName)
                        .font(.title2.weight(.semibold))

                    Text(
                        AppLocalization.format(
                            "settings.about.versionBuild",
                            metadata.version,
                            metadata.build
                        )
                    )
                    .font(.body)
                    .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 4)

            SettingsSection(title: AppLocalization.string("settings.about.updates")) {
                SettingsRow(
                    AppLocalization.string("settings.about.automaticChecks"),
                    description: AppLocalization.string("settings.about.automaticChecks.description")
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: {
                                sparkleUpdater.automaticallyChecksForUpdates
                            },
                            set: {
                                sparkleUpdater.setAutomaticallyChecksForUpdates($0)
                            }
                        )
                    )
                    .labelsHidden()
                    .disabled(!sparkleUpdater.isUpdateCheckConfigured)
                }

                SettingsDivider()

                SettingsRow(
                    AppLocalization.format(
                        "settings.about.installedVersion",
                        metadata.version,
                        metadata.build
                    ),
                    description: sparkleUpdater.isUpdateCheckConfigured
                        ? nil
                        : AppLocalization.string("settings.about.updatesUnavailable")
                ) {
                    Button(AppLocalization.string("settings.about.checkNow")) {
                        sparkleUpdater.checkForUpdates()
                    }
                    .disabled(!sparkleUpdater.canCheckForUpdates)
                }
            }

            SettingsSection(title: AppLocalization.string("settings.about.links")) {
                SettingsRow(
                    AppLocalization.string("settings.about.github"),
                    description: AppLocalization.string("settings.about.github.description")
                ) {
                    Button(AppLocalization.string("settings.about.open")) {
                        NSWorkspace.shared.open(Self.githubURL)
                    }
                }

                SettingsDivider()

                SettingsRow(
                    AppLocalization.string("settings.about.feedback"),
                    description: AppLocalization.string("settings.about.feedback.description")
                ) {
                    Button(AppLocalization.string("settings.about.open")) {
                        NSWorkspace.shared.open(Self.feedbackURL)
                    }
                }
            }
        }
    }
}
