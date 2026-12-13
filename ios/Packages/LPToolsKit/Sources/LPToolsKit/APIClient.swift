import Foundation

public enum LPError: LocalizedError, Equatable {
    case notConfigured
    case badURL
    case unauthorized
    case noDataYet
    case unreachable(String)
    case http(Int)
    case decoding(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured: "Add your LP Tools address and token in Settings."
        case .badURL: "That address isn't a valid URL. It should look like http://192.168.0.11:8787"
        case .unauthorized: "LP Tools refused the token. Copy it again from the tray menu (Phone & widget access → Copy token)."
        case .noDataYet: "LP Tools is still loading your positions. Try again in a minute."
        case .unreachable(let why): "Can't reach LP Tools on your computer (\(why)). Is it running, and is this phone on the same Wi-Fi or Tailscale?"
        case .http(let code): "LP Tools answered with an error (HTTP \(code))."
        case .decoding(let why): "LP Tools sent data this app couldn't read (\(why))."
        }
    }
}

/// Talks to the phone & widget server inside the LP Tools desktop app.
public struct APIClient: Sendable {
    public let baseURL: URL
    public let token: String
    private let session: URLSession

    public init(baseURL: URL, token: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.token = token
        self.session = session
    }

    /// `http://192.168.0.11:8787`, `192.168.0.11:8787` or `pc.tailnet.ts.net:8787` → a usable base URL
    public static func normalize(_ text: String) -> URL? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "http://" + s }
        while s.hasSuffix("/") { s.removeLast() }
        guard let url = URL(string: s), let scheme = url.scheme, ["http", "https"].contains(scheme), url.host != nil else { return nil }
        return url
    }

    public func summary(range: HistoryRange) async throws -> Summary {
        var comps = URLComponents(url: baseURL.appendingPathComponent("api/mobile/summary"), resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "range", value: range.rawValue)]
        guard let url = comps?.url else { throw LPError.badURL }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let data = try await send(request)
        do { return try JSONDecoder.lpTools.decode(Summary.self, from: data) }
        catch { throw LPError.decoding(String(describing: error).prefix(160).description) }
    }

    /// No token needed: checks the address alone
    public func health() async throws -> Health {
        let request = URLRequest(url: baseURL.appendingPathComponent("api/mobile/health"), timeoutInterval: 8)
        let data = try await send(request)
        do { return try JSONDecoder.lpTools.decode(Health.self, from: data) }
        catch { throw LPError.decoding("health") }
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request) }
        catch let e as URLError { throw LPError.unreachable(Self.describe(e)) }
        guard let http = response as? HTTPURLResponse else { throw LPError.http(0) }
        switch http.statusCode {
        case 200: return data
        case 401: throw LPError.unauthorized
        case 503: throw LPError.noDataYet
        default: throw LPError.http(http.statusCode)
        }
    }

    private static func describe(_ e: URLError) -> String {
        switch e.code {
        case .timedOut: "timed out"
        case .cannotConnectToHost: "connection refused"
        case .cannotFindHost, .dnsLookupFailed: "address not found"
        case .notConnectedToInternet: "no network"
        case .appTransportSecurityRequiresSecureConnection: "blocked by App Transport Security"
        default: e.localizedDescription
        }
    }
}
