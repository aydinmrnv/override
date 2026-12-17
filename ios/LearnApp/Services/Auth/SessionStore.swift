import Foundation
import Security
import Synchronization

/// Where the auth session is kept between launches.
nonisolated protocol SessionStore: Sendable {
    func load() -> AuthSession?
    /// Saves `session`, or deletes the stored one when `nil`.
    func save(_ session: AuthSession?)
}

/// Keeps the session in the Keychain, readable after first unlock, never synced off the device.
nonisolated struct KeychainSessionStore: SessionStore {
    var service = "auth"
    var account = "session"

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func load() -> AuthSession? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    func save(_ session: AuthSession?) {
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}

/// For tests and previews.
nonisolated final class InMemorySessionStore: SessionStore {
    private let value: Mutex<AuthSession?>

    init(_ session: AuthSession? = nil) {
        value = Mutex(session)
    }

    func load() -> AuthSession? {
        value.withLock { $0 }
    }

    func save(_ session: AuthSession?) {
        value.withLock { $0 = session }
    }
}
