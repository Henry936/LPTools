import Foundation

/// Sample data shaped exactly like LP Tools' summary (Resources/mock-summary.json, made up: no real wallets), with a
/// generated history for each range. Used by demo mode and every SwiftUI preview.
public enum MockData {
    public static let base: Summary = {
        guard let url = Bundle.module.url(forResource: "mock-summary", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let s = try? JSONDecoder.lpTools.decode(Summary.self, from: data) else {
            fatalError("mock-summary.json is missing or doesn't match the Summary model")
        }
        return s
    }()

    /// The sample summary as of now, with a smooth made-up history for the range
    public static func summary(range: HistoryRange = .week, now: Date = .now) -> Summary {
        var s = base
        s.updatedAt = now
        s.range = range.rawValue
        s.history = history(range: range, end: now, tvl: s.totalTvlUsd, apr: s.combinedApr ?? 0.06)
        return s
    }

    public static var positions: [Position] { base.positions }
    public static func position(_ type: PositionType, outOfRange: Bool = false) -> Position {
        base.positions.first { $0.type == type && (type != .lp || $0.isOutOfRange == outOfRange) } ?? base.positions[0]
    }

    static func history(range: HistoryRange, end: Date, tvl: Double, apr: Double) -> [HistoryPoint] {
        let (count, step): (Int, TimeInterval) = switch range {
        case .day: (96, 900)          // every 15 minutes
        case .week: (168, 3600)       // hourly
        case .month: (120, 6 * 3600)
        case .all: (180, 86400)       // daily
        }
        return (0..<count).map { i in
            let x = Double(i) / Double(count - 1)
            let wave = sin(x * .pi * 3) * 0.012 + sin(x * .pi * 11) * 0.004
            let trend = (x - 1) * (range == .all ? 0.35 : range == .month ? 0.06 : 0.02)
            return HistoryPoint(t: end.addingTimeInterval(-step * Double(count - 1 - i)),
                                tvlUsd: tvl * (1 + trend + wave),
                                apr: apr * (1 + sin(x * .pi * 5) * 0.08))
        }
    }
}
