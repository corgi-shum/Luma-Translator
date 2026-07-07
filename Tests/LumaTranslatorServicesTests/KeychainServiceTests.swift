import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore
import Security

final class KeychainServiceTests: XCTestCase {
    private var sut: KeychainService!
    private var service: String!
    private var legacyService: String!
    private var defaults: UserDefaults!
    private var defaultsSuiteName: String!

    override func setUp() {
        super.setUp()
        let namespace = UUID().uuidString
        service = "com.luma-translator.tests.\(namespace)"
        legacyService = "com.luma-translator.tests.legacy.\(namespace)"
        defaultsSuiteName = "KeychainServiceTests.\(namespace)"
        defaults = UserDefaults(suiteName: defaultsSuiteName)!
        defaults.removePersistentDomain(forName: defaultsSuiteName)
        sut = KeychainService(
            service: service,
            legacyService: legacyService,
            defaults: defaults
        )
        // Clean up any stale items from previous test runs
        sut.delete()
        sut.delete(account: "endpoint.one")
        sut.delete(account: "endpoint.two")
        sut.delete(account: "endpoint.shared")
        deleteLegacyItem(account: "apiKey")
        deleteLegacyItem(account: "endpoint.legacy")
        defaults.removeObject(forKey: SettingsStore.Keys.apiKey)
        // Double-check cleanup
        Thread.sleep(forTimeInterval: 0.01)
        sut.delete()
        sut.delete(account: "endpoint.one")
        sut.delete(account: "endpoint.two")
        sut.delete(account: "endpoint.shared")
        deleteLegacyItem(account: "apiKey")
        deleteLegacyItem(account: "endpoint.legacy")
    }

    override func tearDown() {
        sut.delete()
        sut.delete(account: "endpoint.one")
        sut.delete(account: "endpoint.two")
        sut.delete(account: "endpoint.shared")
        deleteLegacyItem(account: "apiKey")
        deleteLegacyItem(account: "endpoint.legacy")
        defaults.removePersistentDomain(forName: defaultsSuiteName)
        sut = nil
        service = nil
        legacyService = nil
        defaults = nil
        defaultsSuiteName = nil
        super.tearDown()
    }

    func testRetrieveReturnsNilWhenEmpty() {
        XCTAssertNil(sut.retrieve())
    }

    func testSaveAndRetrieveRoundTrips() throws {
        try sut.save(apiKey: "sk-test-123")
        XCTAssertEqual(sut.retrieve(), "sk-test-123")
    }

    func testSaveOverwritesPreviousValue() throws {
        try sut.save(apiKey: "first")
        try sut.save(apiKey: "second")
        XCTAssertEqual(sut.retrieve(), "second")
    }

    func testDeleteRemovesStoredKey() throws {
        try sut.save(apiKey: "sk-delete-me")
        sut.delete()
        XCTAssertNil(sut.retrieve())
    }

    func testDeleteIsIdempotent() {
        sut.delete()
        sut.delete()
        XCTAssertNil(sut.retrieve())
    }

    func testMigratesLegacyValueFromUserDefaults() {
        defaults.set("sk-legacy-key", forKey: SettingsStore.Keys.apiKey)
        let result = sut.retrieve()
        XCTAssertEqual(result, "sk-legacy-key")
        XCTAssertEqual(defaults.string(forKey: SettingsStore.Keys.apiKey), "")
    }

    func testMigrationDoesNotOverwriteExistingKeychainValue() throws {
        try sut.save(apiKey: "sk-existing")
        // Step 1: Verify save and retrieve work
        XCTAssertEqual(sut.retrieve(), "sk-existing", "Save/retrieve should work")
        // Step 2: Set legacy value
        defaults.set("sk-legacy", forKey: SettingsStore.Keys.apiKey)
        // Step 3: Retrieve should still return existing (migration skipped)
        XCTAssertEqual(sut.retrieve(), "sk-existing", "Should not overwrite with legacy")
        // Step 4: UserDefaults NOT cleared because migration was skipped
        XCTAssertEqual(defaults.string(forKey: SettingsStore.Keys.apiKey), "sk-legacy")
    }

    func testEndpointKeysAreStoredIndependently() throws {
        try sut.save(apiKey: "sk-one", account: "endpoint.one")
        try sut.save(apiKey: "sk-two", account: "endpoint.two")

        XCTAssertEqual(sut.retrieve(account: "endpoint.one"), "sk-one")
        XCTAssertEqual(sut.retrieve(account: "endpoint.two"), "sk-two")
    }

    func testContainsReportsWhetherEndpointKeyExistsWithoutRetrievingSecret() throws {
        XCTAssertFalse(sut.contains(account: "endpoint.one"))

        try sut.save(apiKey: "sk-one", account: "endpoint.one")

        XCTAssertTrue(sut.contains(account: "endpoint.one"))
        XCTAssertFalse(sut.contains(account: "endpoint.two"))
    }

    func testEndpointDeleteDoesNotDeleteLegacyKey() throws {
        try sut.save(apiKey: "legacy")
        try sut.save(apiKey: "endpoint", account: "endpoint.one")

        sut.delete(account: "endpoint.one")

        XCTAssertEqual(sut.retrieve(), "legacy")
        XCTAssertNil(sut.retrieve(account: "endpoint.one"))
    }

    func testServiceNamesUseLumaAndRetainTranslatorFallback() {
        XCTAssertEqual(KeychainService.service, "com.luma-translator")
        XCTAssertEqual(KeychainService.legacyService, "com.translator")
    }

    func testInjectedServiceNamespacesKeepItemsIsolated() throws {
        let other = KeychainService(
            service: "com.luma-translator.tests.other.\(UUID().uuidString)",
            legacyService: "com.luma-translator.tests.other-legacy.\(UUID().uuidString)",
            defaults: defaults
        )
        defer {
            other.delete(account: "endpoint.shared")
        }

        try sut.save(apiKey: "first", account: "endpoint.shared")
        try other.save(apiKey: "second", account: "endpoint.shared")

        XCTAssertEqual(sut.retrieve(account: "endpoint.shared"), "first")
        XCTAssertEqual(other.retrieve(account: "endpoint.shared"), "second")
    }

    func testRetrieveMigratesItemFromLegacyService() throws {
        try saveLegacyItem("sk-old-service", account: "endpoint.legacy")

        XCTAssertEqual(sut.retrieve(account: "endpoint.legacy"), "sk-old-service")
        XCTAssertTrue(sut.contains(account: "endpoint.legacy"))
    }

    private func saveLegacyItem(_ value: String, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: legacyService!,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        XCTAssertEqual(status, errSecSuccess)
    }

    private func deleteLegacyItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: legacyService!,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
