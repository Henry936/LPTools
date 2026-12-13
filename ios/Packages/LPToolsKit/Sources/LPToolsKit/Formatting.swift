import Foundation

public enum Fmt {
    /// $296,377 · $1.23M (compact for big numbers when asked)
    public static func usd(_ v: Double?, compact: Bool = false) -> String {
        guard let v, v.isFinite else { return "—" }
        let a = abs(v), sign = v < 0 ? "−" : ""
        if compact {
            if a >= 1e9 { return "\(sign)$\(trim(a / 1e9, 2))B" }
            if a >= 1e6 { return "\(sign)$\(trim(a / 1e6, 2))M" }
            if a >= 1e4 { return "\(sign)$\(trim(a / 1e3, 1))k" }
        }
        return sign + "$" + a.formatted(.number.precision(.fractionLength(a >= 1000 ? 0 : 2)))
    }

    /// 0.0641 → "6.41%" (fractions in, like the API)
    public static func pct(_ v: Double?, signed: Bool = false) -> String {
        guard let v, v.isFinite else { return "—" }
        let p = v * 100, digits = abs(p) < 10 ? 2 : 1
        let s = abs(p).formatted(.number.precision(.fractionLength(digits)))
        return (p < 0 ? "−" : signed && p > 0 ? "+" : "") + s + "%"
    }

    /// Prices like the dashboard: 1.000979, 18.1958, 3,412.5
    public static func price(_ v: Double?) -> String {
        guard let v, v.isFinite else { return "—" }
        let a = abs(v)
        if a >= 1e6 || (a > 0 && a < 1e-6) { return v.formatted(.number.notation(.scientific).precision(.significantDigits(4))) }
        return v.formatted(.number.precision(.significantDigits(7)))
    }

    public static func multiple(_ v: Double?) -> String {
        guard let v, v.isFinite else { return "—" }
        return v.formatted(.number.precision(.fractionLength(2))) + "×"
    }

    public static func shortAddress(_ a: String?) -> String {
        guard let a, a.count > 10 else { return a ?? "—" }
        return "\(a.prefix(6))…\(a.suffix(4))"
    }

    private static func trim(_ v: Double, _ digits: Int) -> String {
        v.formatted(.number.precision(.fractionLength(0...digits)))
    }
}
