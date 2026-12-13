import Foundation
import Security

/// The App Group the app and its widgets share (its id comes from Info.plist `LPAppGroup`, set in Config/Base.xcconfig).
public enum AppGroup {
    public static var id: String {
        (Bundle.main.object(forInfoDictionaryKey: "LPAppGroup") as? String).flatMap { $0.isEmpty || $0.contains("$(") ? nil : $0 } ?? "group.lptools"
    }
    public static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
    /// Shared folder (falls back to the app's own Caches folder when the App Group isn't set up, e.g. in previews)
    public static var folder: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    }
}

/// Where LP Tools is (address in shared defaults) and the token (in the Keychain, shared with the widgets).
public final class ConnectionSettings: @unchecked Sendable {
    public static let shared = ConnectionSettings()
    private let defaults: UserDefaults
    private let keychain: KeychainStore

    public init(defaults: UserDefaults = AppGroup.defaults, keychain: KeychainStore = KeychainStore(account: "lp-tools-token")) {
        self.defaults = defaults
        self.keychain = keychain
    }

    public var baseURLText: String {
        get { defaults.string(forKey: "baseURL") ?? "" }
        set { defaults.set(newValue, forKey: "baseURL") }
    }
    public var token: String {
        get { keychain.read() ?? "" }
        set { newValue.isEmpty ? keychain.delete() : keychain.write(newValue) }
    }
    /// Sample data instead of your PC (for trying the app, or without LP Tools running)
    public var demoMode: Bool {
        get { defaults.bool(forKey: "demoMode") }
        set { defaults.set(newValue, forKey: "demoMode") }
    }
    public var isConfigured: Bool { APIClient.normalize(baseURLText) != nil && !token.isEmpty }

    public func client() throws -> APIClient {
        guard let url = APIClient.normalize(baseURLText), !token.isEmpty else { throw LPError.notConfigured }
        return APIClient(baseURL: url, token: token)
    }
}

/// One generic-password item, in the App Group's Keychain access group so the widgets can read it too.
public struct KeychainStore: Sendable {
    public let account: String
    public let service = "LPTools"

    public init(account: String) { self.account = account }

    private func query(shared: Bool) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        if shared { q[kSecAttrAccessGroup as String] = AppGroup.id }
        return q
    }

    public func read() -> String? {
        for shared in [true, false] {
            var q = query(shared: shared)
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: AnyObject?
            if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data { return String(data: d, encoding: .utf8) }
        }
        return nil
    }

    public func write(_ value: String) {
        delete()
        let data = Data(value.utf8)
        for shared in [true, false] { // without the App Group entitlement (previews, some simulators) fall back to the app's own Keychain
            var q = query(shared: shared)
            q[kSecValueData as String] = data
            q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock // widgets refresh while the phone is locked
            if SecItemAdd(q as CFDictionary, nil) == errSecSuccess { return }
        }
    }

    public func delete() {
        for shared in [true, false] { SecItemDelete(query(shared: shared) as CFDictionary) }
    }
}

/// The last summary for each range, saved in the App Group so the app and widgets show something straight away.
public struct SummaryCache: Sendable {
    public init() {}
    private func file(_ range: HistoryRange) -> URL { AppGroup.folder.appendingPathComponent("summary-\(range.rawValue).json") }

    public func save(_ summary: Summary, range: HistoryRange) {
        guard let data = try? JSONEncoder.lpTools.encode(summary) else { return }
        try? data.write(to: file(range), options: .atomic)
    }

    public func load(range: HistoryRange) -> Summary? {
        guard let data = try? Data(contentsOf: file(range)) else { return nil }
        return try? JSONDecoder.lpTools.decode(Summary.self, from: data)
    }

    /// The newest summary saved for any range (widgets use whichever is freshest)
    public func newest() -> (Summary, HistoryRange)? {
        HistoryRange.allCases.compactMap { r in load(range: r).map { ($0, r) } }.max { $0.0.updatedAt < $1.0.updatedAt }
    }
}

/// Fetches a summary (or the demo one), saving each to the cache. Used by the app and, later, the widgets.
public struct SummaryService: Sendable {
    public let settings: ConnectionSettings
    public let cache: SummaryCache

    public init(settings: ConnectionSettings = .shared, cache: SummaryCache = SummaryCache()) {
        self.settings = settings
        self.cache = cache
    }

    public func cached(range: HistoryRange) -> Summary? {
        settings.demoMode ? MockData.summary(range: range) : cache.load(range: range)
    }

    public func load(range: HistoryRange) async throws -> Summary {
        if settings.demoMode { return MockData.summary(range: range) }
        let summary = try await settings.client().summary(range: range)
        cache.save(summary, range: range)
        return summary
    }
}
