import Foundation

public enum LegacyPreferencesMigrator {
    public static let completionKey = "lumaTranslator.didMigrateLegacyPreferences"
    private static let legacyProductionDomain = "com.translator.app"

    public static func migrateProductionPreferencesIfNeeded(
        destination: UserDefaults = .standard
    ) {
        guard let source = UserDefaults(suiteName: legacyProductionDomain) else {
            return
        }
        migrate(
            source: source,
            destination: destination,
            sourceDomain: legacyProductionDomain
        )
    }

    public static func migrate(
        source: UserDefaults,
        destination: UserDefaults,
        sourceDomain: String
    ) {
        guard !destination.bool(forKey: completionKey),
            let legacyValues = source.persistentDomain(forName: sourceDomain)
        else {
            return
        }

        for (key, value) in legacyValues where destination.object(forKey: key) == nil {
            destination.set(value, forKey: key)
        }
        destination.set(true, forKey: completionKey)
    }
}
