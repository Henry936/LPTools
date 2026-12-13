import SwiftUI

// Small views used by both the app and the widgets.

/// An LP position's range on a price track, with the current price as a marker. The track shows a margin either side of
/// the range so a price just outside it is still visible; a price far outside sits at the end with an arrow.
public struct RangeBar: View {
    let lower: Double, upper: Double, price: Double
    let inRange: Bool
    var height: CGFloat

    public init(lower: Double, upper: Double, price: Double, inRange: Bool, height: CGFloat = 6) {
        self.lower = lower; self.upper = upper; self.price = price; self.inRange = inRange; self.height = height
    }

    public init?(_ p: Position, height: CGFloat = 6) {
        guard p.type == .lp, let lo = p.rangeLower, let hi = p.rangeUpper, let cur = p.currentPrice, hi > lo else { return nil }
        self.init(lower: lo, upper: hi, price: cur, inRange: p.inRange ?? (lo <= cur && cur <= hi), height: height)
    }

    private var tint: Color { inRange ? .green : .red }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let span = upper - lower, lo = lower - span * 0.35, hi = upper + span * 0.35 // margin either side
            let x = { (v: Double) -> CGFloat in CGFloat((v - lo) / (hi - lo)) * w }
            let px = min(max(x(price), 0), w), clipped = price < lo || price > hi
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2)).frame(height: height)
                Capsule().fill(tint.opacity(0.55)).frame(width: max(2, x(upper) - x(lower)), height: height).offset(x: x(lower))
                Group {
                    if clipped {
                        Image(systemName: price < lo ? "arrowtriangle.left.fill" : "arrowtriangle.right.fill")
                            .font(.system(size: height + 4)).foregroundStyle(tint)
                    } else {
                        Circle().fill(Color.primary).overlay(Circle().stroke(tint, lineWidth: 2))
                            .frame(width: height + 6, height: height + 6)
                    }
                }
                .offset(x: px - (height + 6) / 2)
            }
            .frame(height: geo.size.height)
        }
        .frame(height: height + 8)
        .accessibilityElement()
        .accessibilityLabel(inRange ? "In range" : "Out of range")
    }
}

public struct InRangeBadge: View {
    let inRange: Bool
    public init(inRange: Bool) { self.inRange = inRange }
    public var body: some View {
        Text(inRange ? "In range" : "Out of range")
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background((inRange ? Color.green : Color.red).opacity(0.18), in: Capsule())
            .foregroundStyle(inRange ? Color.green : Color.red)
    }
}

/// Health factor coloured like the dashboard: under 1.1 at risk, under 1.5 watch
public struct HealthText: View {
    let hf: Double?
    public init(_ hf: Double?) { self.hf = hf }
    public static func color(_ hf: Double?) -> Color {
        guard let hf else { return .secondary }
        return hf < HealthLevel.riskBelow ? .red : hf < HealthLevel.watchBelow ? .orange : .green
    }
    public var body: some View {
        Text(hf.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "∞")
            .foregroundStyle(Self.color(hf))
    }
}
