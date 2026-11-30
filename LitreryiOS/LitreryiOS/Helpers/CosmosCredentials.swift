import Foundation

/// Cosmos connection details, now only needed for the one-time move to iCloud.
///
/// - The endpoint is baked in at build time (Info.plist ← the gitignored
///   `Config/Secrets.xcconfig`). It names the account but grants no access on its own.
/// - The primary key is never compiled in. Older versions of the app saved it in
///   this device's Keychain; `MoveToICloudView` uses it if present and forgets it
///   once the move succeeds.
enum CosmosCredentials {
    /// Unchanged from the old seed-based flow so existing installs keep their key.
    private static let keychainKey = "cosmosMasterKey"

    static func endpoint() -> URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "CosmosEndpoint") as? String,
              !raw.isEmpty, let url = URL(string: raw), url.host() != nil else { return nil }
        return url
    }

    static func masterKey() -> String? {
        guard let key = try? KeychainService().get(keychainKey), !key.isEmpty else { return nil }
        return key
    }

    static func forgetMasterKey() {
        try? KeychainService().delete(keychainKey)
    }
}
