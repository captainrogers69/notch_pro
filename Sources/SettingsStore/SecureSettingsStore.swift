import Foundation
import Security

enum KeychainError: Error, Equatable {
    case unhandledError(status: OSStatus)
    case dataConversionError
}

@MainActor
final class SecureSettingsStore {
    static let shared = SecureSettingsStore()

    private let service: String

    // `service` param enables test isolation — tests pass a unique UUID-suffixed service string
    init(service: String = "com.notchpro.app.secrets") {
        self.service = service
    }

    func setAPIKey(_ value: String, for provider: AIProviderID) throws {
        let account = provider.rawValue + ".apiKey"
        try set(value, account: account)
    }

    func apiKey(for provider: AIProviderID) -> String? {
        let account = provider.rawValue + ".apiKey"
        return try? get(account: account)
    }

    func deleteAPIKey(for provider: AIProviderID) throws {
        let account = provider.rawValue + ".apiKey"
        try delete(account: account)
    }

    private func set(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let deleteQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        SecItemDelete(deleteQuery as CFDictionary)
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData: data
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandledError(status: status)
        }
    }

    private func get(account: String) throws -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else {
            throw KeychainError.unhandledError(status: status)
        }
        guard let data = result as? Data, let string = String(data: data, encoding: .utf8) else {
            throw KeychainError.dataConversionError
        }
        return string
    }

    private func delete(account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unhandledError(status: status)
        }
    }
}
