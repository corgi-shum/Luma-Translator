import Foundation

@Observable
@MainActor
public final class LanguageManager {
    public static let shared = LanguageManager()

    @ObservationIgnored private let defaults: UserDefaults
    public private(set) var appLanguage: String

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.appLanguage = defaults.string(forKey: SettingsStore.Keys.appLanguage) ?? SettingsStore.Defaults.appLanguage
    }

    public func setLanguage(_ code: String) {
        appLanguage = code
        defaults.set(code, forKey: SettingsStore.Keys.appLanguage)
    }

    public func localizedBundle(for moduleBundle: Bundle) -> Bundle {
        return Self.localizedBundleSync(for: moduleBundle, language: appLanguage)
    }

    /// Nonisolated bundle resolution for use from non-MainActor contexts.
    nonisolated public static func localizedBundleSync(for moduleBundle: Bundle, language: String) -> Bundle {
        if language.isEmpty { return moduleBundle }

        for candidate in [language, language.lowercased()] {
            if let path = moduleBundle.path(forResource: candidate, ofType: "lproj"),
                let bundle = Bundle(path: path)
            {
                return bundle
            }
        }

        return moduleBundle
    }
}
