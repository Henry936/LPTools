import Foundation

// The JSON served by LP Tools on your PC: GET /api/mobile/summary?range=… (see desktop/README.md in LP Tools).
// Every APR is a fraction (0.05 = 5%); every value is USD.

public struct Summary: Codable, Hashable, Sendable {
    public var updatedAt: Date
    public var totalTvlUsd: Double
    /// Σ(value × APR) ÷ Σ(value) over positions with a known rate (wallet coins and unclaimed rewards excluded)
    public var combinedApr: Double?
    public var yearlyUsd: Double?
    public var inRangeCount: Int
    public var outOfRangeCount: Int
    public var split: Split?
    public var wallets: [Wallet]?
    public var range: String?
    public var history: [HistoryPoint]
    public var positions: [Position]

    public struct Split: Codable, Hashable, Sendable {
        public var lpUsd: Double?
        public var loopsUsd: Double?
        public var pendleUsd: Double?
        public var curveUsd: Double?
        public var walletUsd: Double?
        public var unclaimedUsd: Double?
    }

    public struct Wallet: Codable, Hashable, Sendable, Identifiable {
        public var address: String
        public var label: String?
        public var totalUsd: Double?
        public var id: String { address }
    }

    /// Out-of-range LPs first, then positions whose health factor is low, then by value
    public var positionsByAttention: [Position] {
        positions.sorted { a, b in
            if a.needsAttention != b.needsAttention { return a.needsAttention }
            return a.valueUsd > b.valueUsd
        }
    }
}

public struct HistoryPoint: Codable, Hashable, Sendable, Identifiable {
    public var t: Date
    public var tvlUsd: Double
    public var apr: Double?
    public var id: Date { t }
}

public enum PositionType: String, Codable, Hashable, Sendable, CaseIterable {
    case lp, lend, loop, stake, vault, pendle, curve, other

    // Types this app doesn't know yet (added to LP Tools later) decode as .other instead of failing
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PositionType(rawValue: raw) ?? .other
    }

    public var label: String {
        switch self {
        case .lp: "LP"
        case .lend: "Lending"
        case .loop: "Loop"
        case .stake: "Staked"
        case .vault: "Vault LP"
        case .pendle: "Pendle"
        case .curve: "Curve"
        case .other: "Other"
        }
    }
}

public struct Position: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var type: PositionType
    public var protocolName: String
    public var chain: String
    public var name: String
    public var wallet: String?
    public var valueUsd: Double
    public var apr: Double?
    // LP only
    public var inRange: Bool?
    public var rangeLower: Double?
    public var rangeUpper: Double?
    public var currentPrice: Double?
    public var priceUnit: String?
    public var staked: Bool?
    // lending / loops
    public var healthFactor: Double?
    public var leverage: Double?
    public var netApr: Double?
    public var collateralUsd: Double?
    public var debtUsd: Double?
    public var unclaimedUsd: Double?

    enum CodingKeys: String, CodingKey {
        case id, type, chain, name, wallet, valueUsd, apr, inRange, rangeLower, rangeUpper, currentPrice, priceUnit, staked
        case healthFactor, leverage, netApr, collateralUsd, debtUsd, unclaimedUsd
        case protocolName = "protocol"
    }

    public var isOutOfRange: Bool { type == .lp && inRange == false }
    public var isLowHealth: Bool { (healthFactor ?? .infinity) < HealthLevel.watchBelow }
    public var needsAttention: Bool { isOutOfRange || isLowHealth }

    /// How far the price is from the nearer edge of the range, as a fraction of the price (LP in range only)
    public var edgeDistance: Double? {
        guard let lo = rangeLower, let hi = rangeUpper, let p = currentPrice, p > 0, inRange == true else { return nil }
        return min(p - lo, hi - p) / p
    }
}

public enum HealthLevel {
    public static let riskBelow = 1.1
    public static let watchBelow = 1.5
}

public enum HistoryRange: String, CaseIterable, Identifiable, Sendable, Codable {
    case day = "24h", week = "7d", month = "30d", all = "all"
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .day: "24H"
        case .week: "7D"
        case .month: "30D"
        case .all: "All"
        }
    }
}

public struct Health: Codable, Sendable {
    public var ok: Bool
    public var updatedAt: Date?
}

// ISO 8601 dates with or without fractional seconds (LP Tools sends milliseconds)
extension JSONDecoder {
    public static let lpTools: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            if let date = LPDate.parse(s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not an ISO 8601 date: \(s)"))
        }
        return d
    }()
}

extension JSONEncoder {
    public static let lpTools: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(LPDate.format(date))
        }
        return e
    }()
}

enum LPDate {
    static func parse(_ s: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: s) { return d }
        return ISO8601DateFormatter().date(from: s)
    }
    static func format(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }
}
