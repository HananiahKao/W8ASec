import Foundation
import Security
import os

nonisolated struct GoogleOAuthToken: Codable, Equatable, Sendable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
}

/// Persists a single `GoogleOAuthToken` as a generic-password Keychain item.
///
/// Every query is scoped by `service` (plus a fixed account name), so stores created with
/// different `service` strings never see each other's items.
nonisolated final class KeychainTokenStore: @unchecked Sendable {
    private static let account = "google-oauth-token"
    private static let logger = Logger(subsystem: "com.hananiah.W8ASec", category: "KeychainTokenStore")

    private let service: String

    init(service: String = "com.w8asec.google-oauth") {
        self.service = service
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    func load() -> GoogleOAuthToken? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            if status != errSecItemNotFound {
                Self.logger.error("Keychain load failed: \(status)")
            }
            return nil
        }
        return try? JSONDecoder().decode(GoogleOAuthToken.self, from: data)
    }

    func save(_ token: GoogleOAuthToken) {
        guard let data = try? JSONEncoder().encode(token) else { return }

        let updateStatus = SecItemUpdate(
            baseQuery as CFDictionary,
            [kSecValueData as String: data] as CFDictionary
        )
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            Self.logger.error("Keychain update failed: \(updateStatus)")
            return
        }

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus != errSecSuccess {
            Self.logger.error("Keychain add failed: \(addStatus)")
        }
    }

    func clear() {
        let status = SecItemDelete(baseQuery as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            Self.logger.error("Keychain delete failed: \(status)")
        }
    }
}
