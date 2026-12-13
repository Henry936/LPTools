import Foundation

/// lptools:// links: the widgets open these, the app's Router handles them.
public enum DeepLink {
    public static let dashboard = URL(string: "lptools://dashboard")!
    public static let positions = URL(string: "lptools://positions")!

    /// lptools://position/<id> (ids contain ':' and '/', so everything but letters and digits is percent-encoded)
    public static func position(_ id: String) -> URL {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id
        return URL(string: "lptools://position/\(encoded)") ?? dashboard
    }
}
