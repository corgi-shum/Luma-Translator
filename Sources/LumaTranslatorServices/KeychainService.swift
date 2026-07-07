import Foundation
import Observation
import Security
import LumaTranslatorCore

public protocol KeychainProvider: AnyObject, Sendable {
    func contains(account: String) -> Bool
    func retrieve() -> String?
    func retrieve(account: String) -> String?
}

@Observable
public final class KeychainService: KeychainProvider, @unchecked Sendable {
    static let service = "com.luma-translator"
    static let legacyService = "com.translator"
    private let account = "apiKey"
    private let currentService: String
    private let legacyServiceName: String
    private let defaults: UserDefaults

    public convenience init() {
        self.init(
            service: Self.service,
            legacyService: Self.legacyService,
            defaults: .standard
        )
    }

    init(service: String, legacyService: String, defaults: UserDefaults) {
        currentService = service
        legacyServiceName = legacyService
        self.defaults = defaults
    }

    public func save(apiKey: String) throws {
        try save(apiKey: apiKey, account: account)
    }

    public func save(apiKey: String, account: String) throws {
        try save(apiKey: apiKey, account: account, service: currentService)
    }

    private func save(apiKey: String, account: String, service: String) throws {
        guard let data = apiKey.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
        ]
        let addStatus = SecItemAdd(query as CFDictionary, nil)
        if addStatus == errSecDuplicateItem {
            let updateQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
            ]
            let updateAttributes: [String: Any] = [
                kSecValueData as String: data
            ]
            let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttributes as CFDictionary)
            if updateStatus != errSecSuccess {
                throw KeychainError.saveFailed(updateStatus)
            }
        } else if addStatus != errSecSuccess {
            throw KeychainError.saveFailed(addStatus)
        }
    }

    public func retrieve() -> String? {
        migrateLegacyIfNeeded()
        return retrieveWithLegacyFallback(account: account)
    }

    public func retrieve(account: String) -> String? {
        retrieveWithLegacyFallback(account: account)
    }

    public func contains(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: currentService,
            kSecAttrAccount as String: account,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess
    }

    public func delete() {
        delete(account: account)
    }

    public func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: currentService,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }

    private func retrieveRaw(account: String) -> String? {
        retrieveRaw(account: account, service: currentService)
    }

    private func retrieveRaw(account: String, service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func retrieveWithLegacyFallback(account: String) -> String? {
        if let current = retrieveRaw(account: account) {
            return current
        }
        guard let legacy = retrieveRaw(account: account, service: legacyServiceName) else {
            return nil
        }
        try? save(apiKey: legacy, account: account)
        return legacy
    }

    private func migrateLegacyIfNeeded() {
        guard retrieveWithLegacyFallback(account: account) == nil else { return }
        let legacy = defaults.string(forKey: SettingsStore.Keys.apiKey)
        if let legacy, !legacy.isEmpty {
            try? save(apiKey: legacy, account: account)
            defaults.set("", forKey: SettingsStore.Keys.apiKey)
        }
    }
}

enum KeychainError: LocalizedError {
    case saveFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .saveFailed(let status):
            return "Keychain save failed with status \(status)"
        }
    }
}
