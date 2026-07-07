import Foundation
import Testing
@testable import LumaTranslatorServices

@Suite(.serialized)
struct LegacyPreferencesMigratorTests {
    @Test
    func copiesLegacyValuesOnlyWhenDestinationIsAbsent() {
        let oldName = "test.legacy.\(UUID().uuidString)"
        let newName = "test.current.\(UUID().uuidString)"
        let old = UserDefaults(suiteName: oldName)!
        let new = UserDefaults(suiteName: newName)!
        defer {
            old.removePersistentDomain(forName: oldName)
            new.removePersistentDomain(forName: newName)
        }
        old.set("ja", forKey: "sourceLanguage")
        old.set("zh-Hans", forKey: "targetLanguage")
        new.set("fr", forKey: "targetLanguage")

        LegacyPreferencesMigrator.migrate(
            source: old,
            destination: new,
            sourceDomain: oldName
        )

        #expect(new.string(forKey: "sourceLanguage") == "ja")
        #expect(new.string(forKey: "targetLanguage") == "fr")
        #expect(new.bool(forKey: LegacyPreferencesMigrator.completionKey))
    }

    @Test
    func completedMigrationDoesNotOverwriteLaterValues() {
        let oldName = "test.legacy.\(UUID().uuidString)"
        let newName = "test.current.\(UUID().uuidString)"
        let old = UserDefaults(suiteName: oldName)!
        let new = UserDefaults(suiteName: newName)!
        defer {
            old.removePersistentDomain(forName: oldName)
            new.removePersistentDomain(forName: newName)
        }
        old.set("ja", forKey: "sourceLanguage")

        LegacyPreferencesMigrator.migrate(
            source: old,
            destination: new,
            sourceDomain: oldName
        )
        new.set("de", forKey: "sourceLanguage")
        LegacyPreferencesMigrator.migrate(
            source: old,
            destination: new,
            sourceDomain: oldName
        )

        #expect(new.string(forKey: "sourceLanguage") == "de")
    }

    @Test
    func missingLegacyDomainDoesNotMarkMigrationComplete() {
        let oldName = "test.legacy.\(UUID().uuidString)"
        let newName = "test.current.\(UUID().uuidString)"
        let old = UserDefaults(suiteName: oldName)!
        let new = UserDefaults(suiteName: newName)!
        defer {
            old.removePersistentDomain(forName: oldName)
            new.removePersistentDomain(forName: newName)
        }

        LegacyPreferencesMigrator.migrate(
            source: old,
            destination: new,
            sourceDomain: oldName
        )

        #expect(new.object(forKey: LegacyPreferencesMigrator.completionKey) == nil)
    }
}
