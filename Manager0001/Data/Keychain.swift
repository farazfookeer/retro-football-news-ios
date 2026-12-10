import Foundation
import Security

/// Where secrets live. The real store is the Keychain; tests use an in-memory one.
protocol SecretStore: AnyObject {
    func secret(for account: String) -> String?
    @discardableResult func setSecret(_ value: String, for account: String) -> Bool
    @discardableResult func removeSecret(for account: String) -> Bool
}

/// Keychain wrapper for the user's AI keys. Keys are never logged, never written to
/// UserDefaults or SwiftData, and only ever sent to the chosen AI provider.
final class Keychain: SecretStore {
    static let shared = Keychain()
    private let service: String

    init(service: String = (Bundle.main.bundleIdentifier ?? "manager0001") + ".ai-keys") {
        self.service = service
    }

    private func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    func secret(for account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    func setSecret(_ value: String, for account: String) -> Bool {
        let data = Data(value.utf8)
        SecItemDelete(baseQuery(account) as CFDictionary)
        var query = baseQuery(account)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    @discardableResult
    func removeSecret(for account: String) -> Bool {
        let status = SecItemDelete(baseQuery(account) as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    /// "sk-...abcd": enough to recognise a key without showing it.
    static func masked(_ key: String) -> String {
        guard key.count > 8 else { return String(repeating: "•", count: max(key.count, 4)) }
        return "\(key.prefix(3))...\(key.suffix(4))"
    }
}

final class InMemorySecretStore: SecretStore {
    private var values: [String: String] = [:]

    func secret(for account: String) -> String? { values[account] }

    @discardableResult
    func setSecret(_ value: String, for account: String) -> Bool {
        values[account] = value
        return true
    }

    @discardableResult
    func removeSecret(for account: String) -> Bool {
        values[account] = nil
        return true
    }
}
