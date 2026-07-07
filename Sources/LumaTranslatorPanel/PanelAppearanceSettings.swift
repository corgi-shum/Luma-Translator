import AppKit
import CoreGraphics
import Foundation
import LumaTranslatorCore

public enum PanelAppearanceSettings {
    public static let compactWidth: CGFloat = 360
    public static let mediumWidth: CGFloat = 420
    public static let wideWidth: CGFloat = 500

    public static func panelWidth(for value: String) -> CGFloat {
        switch value {
        case "Compact":
            compactWidth
        case "Wide":
            wideWidth
        default:
            mediumWidth
        }
    }

    public static func currentPanelWidth(defaults: UserDefaults = .standard) -> CGFloat {
        panelWidth(
            for: defaults.string(forKey: SettingsStore.Keys.appearancePanelWidth)
                ?? SettingsStore.Defaults.appearancePanelWidth
        )
    }

    public static func currentShadowOutset(defaults: UserDefaults = .standard) -> CGFloat {
        guard defaults.object(forKey: SettingsStore.Keys.appearanceShadowIntensity) != nil else {
            return shadowOutset(for: SettingsStore.Defaults.appearanceShadowIntensity)
        }
        return shadowOutset(
            for: CGFloat(defaults.double(forKey: SettingsStore.Keys.appearanceShadowIntensity))
        )
    }

    public static func shadowOutset(for intensity: CGFloat) -> CGFloat {
        ceil((18 + 10) * shadowIntensity(intensity))
    }

    public static func windowWidth(contentWidth: CGFloat, shadowIntensity: CGFloat) -> CGFloat {
        windowWidth(contentWidth: contentWidth, shadowOutset: shadowOutset(for: shadowIntensity))
    }

    public static func windowWidth(contentWidth: CGFloat, shadowOutset: CGFloat) -> CGFloat {
        contentWidth + shadowOutset * 2
    }

    public static func windowHeight(contentHeight: CGFloat, shadowOutset: CGFloat) -> CGFloat {
        contentHeight + shadowOutset * 2
    }

    public static func material(for value: String) -> NSVisualEffectView.Material {
        switch value {
        case "HUD Window":
            .hudWindow
        case "Popover":
            .popover
        case "Sidebar":
            .sidebar
        default:
            .menu
        }
    }

    public static func fontSize(_ value: CGFloat) -> CGFloat {
        clamp(value, min: 12, max: 24)
    }

    public static func lineSpacing(_ value: CGFloat) -> CGFloat {
        clamp(value, min: 0, max: 12)
    }

    public static func cornerRadius(_ value: CGFloat) -> CGFloat {
        clamp(value, min: 8, max: 28)
    }

    public static func opacity(_ value: CGFloat) -> CGFloat {
        clamp(value, min: 0, max: 1)
    }

    public static func shadowIntensity(_ value: CGFloat) -> CGFloat {
        clamp(value, min: 0, max: 1)
    }

    private static func clamp(_ value: CGFloat, min lowerBound: CGFloat, max upperBound: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
