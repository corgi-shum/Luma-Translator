import SwiftUI
import LumaTranslatorCore

struct AppearanceSettingsView: View {
    // Theme
    @AppStorage(SettingsStore.Keys.appearanceTheme)
    private var theme = SettingsStore.Defaults.appearanceTheme

    // Font
    @AppStorage(SettingsStore.Keys.appearanceFontFamily)
    private var fontFamily = SettingsStore.Defaults.appearanceFontFamily
    @AppStorage(SettingsStore.Keys.appearanceFontSize)
    private var fontSize = SettingsStore.Defaults.appearanceFontSize
    @AppStorage(SettingsStore.Keys.appearanceLineSpacing)
    private var lineSpacing = SettingsStore.Defaults.appearanceLineSpacing

    // Glass Effect
    @AppStorage(SettingsStore.Keys.appearanceGlassMaterial)
    private var glassMaterial = SettingsStore.Defaults.appearanceGlassMaterial
    @AppStorage(SettingsStore.Keys.appearanceGlassOpacity)
    private var glassOpacity = SettingsStore.Defaults.appearanceGlassOpacity

    // Panel
    @AppStorage(SettingsStore.Keys.appearancePanelWidth)
    private var panelWidth = SettingsStore.Defaults.appearancePanelWidth
    @AppStorage(SettingsStore.Keys.appearanceCornerRadius)
    private var cornerRadius = SettingsStore.Defaults.appearanceCornerRadius
    @AppStorage(SettingsStore.Keys.appearanceShadowIntensity)
    private var shadowIntensity = SettingsStore.Defaults.appearanceShadowIntensity

    var body: some View {
        SettingsPage(title: AppLocalization.string("settings.appearance.title")) {
            themeSection
            fontSection
            glassEffectSection
            panelSection
            resetSection
        }
    }

    // MARK: - Theme

    private var themeSection: some View {
        SettingsSection(title: AppLocalization.string("settings.appearance.theme")) {
            SettingsRow(AppLocalization.string("settings.appearance.theme")) {
                Picker("", selection: $theme) {
                    Label(AppLocalization.string("settings.appearance.theme.light"), systemImage: "sun.max")
                        .tag("Light")
                    Label(AppLocalization.string("settings.appearance.theme.dark"), systemImage: "moon.fill")
                        .tag("Dark")
                    Label(AppLocalization.string("settings.appearance.theme.system"), systemImage: "desktopcomputer")
                        .tag("System")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 220)
            }
        }
    }

    // MARK: - Font

    private var fontSection: some View {
        SettingsSection(title: AppLocalization.string("settings.appearance.font")) {
            SettingsRow(AppLocalization.string("settings.appearance.fontFamily")) {
                Picker("", selection: $fontFamily) {
                    Text(AppLocalization.string("settings.appearance.fontFamily.systemDefault"))
                        .tag("System Default")
                    Text(AppLocalization.string("settings.appearance.fontFamily.monospace"))
                        .tag("Monospace")
                    Text(AppLocalization.string("settings.appearance.fontFamily.custom"))
                        .tag("Custom…")
                }
                .labelsHidden()
                .frame(width: 160)
            }

            SettingsDivider()

            SettingsRow(AppLocalization.string("settings.appearance.fontSize")) {
                AppearanceSliderRow(
                    value: $fontSize,
                    range: 12...24,
                    step: 1,
                    minimumLabel: "12",
                    maximumLabel: "24",
                    valueText: "\(Int(fontSize))"
                )
            }

            SettingsDivider()

            SettingsRow(AppLocalization.string("settings.appearance.lineSpacing")) {
                AppearanceSliderRow(
                    value: $lineSpacing,
                    range: 0...12,
                    step: 1,
                    minimumLabel: "0",
                    maximumLabel: "12",
                    valueText: "\(Int(lineSpacing))"
                )
            }

            SettingsDivider()

            VStack(alignment: .leading, spacing: 6) {
                Text(AppLocalization.string("settings.appearance.preview"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(AppLocalization.string("settings.appearance.preview.text"))
                    .font(previewFont)
                    .lineSpacing(lineSpacing)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(.separator.opacity(0.35), lineWidth: 0.5)
                    }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private var previewFont: Font {
        switch fontFamily {
        case "Monospace":
            return .system(size: fontSize, design: .monospaced)
        case "Custom…":
            return .system(size: fontSize)
        default:
            return .system(size: fontSize)
        }
    }

    // MARK: - Glass Effect

    private var glassEffectSection: some View {
        SettingsSection(title: AppLocalization.string("settings.appearance.glassEffect")) {
            SettingsRow(AppLocalization.string("settings.appearance.material")) {
                Picker("", selection: $glassMaterial) {
                    Text(AppLocalization.string("settings.appearance.material.menu"))
                        .tag("Menu")
                    Text(AppLocalization.string("settings.appearance.material.hudWindow"))
                        .tag("HUD Window")
                    Text(AppLocalization.string("settings.appearance.material.popover"))
                        .tag("Popover")
                    Text(AppLocalization.string("settings.appearance.material.sidebar"))
                        .tag("Sidebar")
                }
                .labelsHidden()
                .frame(width: 140)
            }

            SettingsDivider()

            SettingsRow(AppLocalization.string("settings.appearance.opacity")) {
                AppearanceSliderRow(
                    value: $glassOpacity,
                    range: 0...1,
                    minimumLabel: AppLocalization.string("settings.appearance.opacity.transparent"),
                    maximumLabel: AppLocalization.string("settings.appearance.opacity.opaque"),
                    valueText: "\(Int(glassOpacity * 100))%",
                    sliderWidth: 120,
                    endpointWidth: 116
                )
            }
        }
    }

    // MARK: - Panel

    private var panelSection: some View {
        SettingsSection(title: AppLocalization.string("settings.appearance.panel")) {
            SettingsRow(AppLocalization.string("settings.appearance.width")) {
                Picker("", selection: $panelWidth) {
                    Text(AppLocalization.string("settings.appearance.width.compact"))
                        .tag("Compact")
                    Text(AppLocalization.string("settings.appearance.width.medium"))
                        .tag("Medium")
                    Text(AppLocalization.string("settings.appearance.width.wide"))
                        .tag("Wide")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 220)
            }

            SettingsDivider()

            SettingsRow(AppLocalization.string("settings.appearance.cornerRadius")) {
                AppearanceSliderRow(
                    value: $cornerRadius,
                    range: 8...28,
                    step: 1,
                    minimumLabel: "8",
                    maximumLabel: "28",
                    valueText: "\(Int(cornerRadius))"
                )
            }

            SettingsDivider()

            SettingsRow(AppLocalization.string("settings.appearance.shadow")) {
                AppearanceSliderRow(
                    value: $shadowIntensity,
                    range: 0...1,
                    minimumLabel: AppLocalization.string("settings.appearance.shadow.none"),
                    maximumLabel: AppLocalization.string("settings.appearance.shadow.heavy"),
                    valueText: "\(Int(shadowIntensity * 100))%",
                    sliderWidth: 150,
                    endpointWidth: 48
                )
            }
        }
    }

    private var resetSection: some View {
        HStack {
            Spacer()
            Button {
                resetAppearanceSettings()
            } label: {
                Text(AppLocalization.string("settings.appearance.restoreDefaults"))
            }
            .buttonStyle(.bordered)
        }
    }

    private func resetAppearanceSettings() {
        AppearanceSettingsDefaults.reset()
        theme = SettingsStore.Defaults.appearanceTheme
        fontFamily = SettingsStore.Defaults.appearanceFontFamily
        fontSize = SettingsStore.Defaults.appearanceFontSize
        lineSpacing = SettingsStore.Defaults.appearanceLineSpacing
        glassMaterial = SettingsStore.Defaults.appearanceGlassMaterial
        glassOpacity = SettingsStore.Defaults.appearanceGlassOpacity
        panelWidth = SettingsStore.Defaults.appearancePanelWidth
        cornerRadius = SettingsStore.Defaults.appearanceCornerRadius
        shadowIntensity = SettingsStore.Defaults.appearanceShadowIntensity
    }
}

private struct AppearanceSliderRow: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    let minimumLabel: String
    let maximumLabel: String
    let valueText: String
    var sliderWidth: CGFloat = 160
    var endpointWidth: CGFloat = 24
    var valueWidth: CGFloat = 36

    var body: some View {
        HStack(spacing: 8) {
            sliderEndpointLabel(minimumLabel, alignment: .leading)
            slider
                .frame(width: sliderWidth)
            sliderEndpointLabel(maximumLabel, alignment: .trailing)
            Text(valueText)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(width: valueWidth, alignment: .trailing)
        }
    }

    @ViewBuilder
    private var slider: some View {
        if let step {
            Slider(value: $value, in: range, step: step)
        } else {
            Slider(value: $value, in: range)
        }
    }

    private func sliderEndpointLabel(_ text: String, alignment: Alignment) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .frame(width: endpointWidth, alignment: alignment)
    }
}
