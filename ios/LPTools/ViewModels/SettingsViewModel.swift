import Foundation
import Observation
import LPToolsKit

/// Edits the connection settings (address in shared defaults, token in the Keychain) and tests them.
@MainActor
@Observable
final class SettingsViewModel {
    enum TestResult: Equatable { case none, testing, ok(String), failed(String) }

    var address: String
    var token: String
    var demoMode: Bool
    private(set) var test: TestResult = .none
    private let settings: ConnectionSettings

    init(settings: ConnectionSettings = .shared) {
        self.settings = settings
        address = settings.baseURLText
        token = settings.token
        demoMode = settings.demoMode
    }

    func applyDemoMode() { settings.demoMode = demoMode }

    var hasChanges: Bool { address != settings.baseURLText || token != settings.token }
    var addressValid: Bool { APIClient.normalize(address) != nil }

    func save() {
        settings.baseURLText = APIClient.normalize(address)?.absoluteString ?? address.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        address = settings.baseURLText
        token = settings.token
    }

    /// Address first (no token needed), then the token, so the message says which one is wrong
    func runTest() async {
        guard let url = APIClient.normalize(address) else { test = .failed(LPError.badURL.errorDescription ?? ""); return }
        test = .testing
        let client = APIClient(baseURL: url, token: token.trimmingCharacters(in: .whitespacesAndNewlines))
        do {
            let health = try await client.health()
            guard health.ok else { test = .failed("LP Tools answered but isn't ready."); return }
            let s = try await client.summary(range: .day)
            test = .ok("Connected · \(Fmt.usd(s.totalTvlUsd)) across \(s.positions.count) positions")
        } catch {
            test = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }
}
