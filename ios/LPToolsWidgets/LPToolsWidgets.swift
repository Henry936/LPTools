import WidgetKit
import SwiftUI
import Charts
import LPToolsKit

@main
struct LPToolsWidgetBundle: WidgetBundle {
    var body: some Widget { LPToolsWidget() }
}

struct LPToolsWidget: Widget {
    let kind = "LPToolsSummary"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { LPToolsWidgetView(entry: $0) }
            .configurationDisplayName("LP Tools")
            .description("Total value, Combined APR, and LP positions out of range.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct LPToolsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SummaryEntry

    var body: some View {
        content
            .widgetURL(DeepLink.dashboard) // the large widget's rows open their own position instead
            .containerBackground(for: .widget) { background }
    }

    @ViewBuilder private var content: some View {
        if let s = entry.summary {
            switch family {
            case .systemSmall: SmallView(s: s, entry: entry)
            case .systemMedium: MediumView(s: s, entry: entry)
            case .systemLarge: LargeView(s: s, entry: entry)
            case .accessoryRectangular: RectangularView(s: s)
            case .accessoryCircular: CircularView(s: s)
            case .accessoryInline: InlineView(s: s)
            default: SmallView(s: s, entry: entry)
            }
        } else {
            NotSetUpView(problem: entry.problem, compact: family.isAccessory)
        }
    }

    @ViewBuilder private var background: some View {
        if family.isAccessory {
            Color.clear
        } else if (entry.summary?.outOfRangeCount ?? 0) > 0 {
            // a red wash when something is out of range, so it stands out on the home screen
            LinearGradient(colors: [Color.red.opacity(0.22), Color(.systemBackground)], startPoint: .top, endPoint: .center)
        } else {
            Color(.systemBackground)
        }
    }
}

extension WidgetFamily {
    var isAccessory: Bool { [.accessoryRectangular, .accessoryCircular, .accessoryInline].contains(self) }
}

// MARK: - Home screen

struct SmallView: View {
    let s: Summary, entry: SummaryEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Header(entry: entry)
            Spacer(minLength: 0)
            Text(Fmt.usd(s.totalTvlUsd, compact: true))
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5).lineLimit(1)
            Text("\(Fmt.pct(s.combinedApr)) APR")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle((s.combinedApr ?? 0) < 0 ? Color.red : Color.green)
            Spacer(minLength: 0)
            RangeCounts(inRange: s.inRangeCount, outOfRange: s.outOfRangeCount)
        }
    }
}

struct MediumView: View {
    let s: Summary, entry: SummaryEntry
    var body: some View {
        HStack(spacing: 14) {
            SmallView(s: s, entry: entry)
            VStack(alignment: .trailing, spacing: 4) {
                Sparkline(points: s.history)
                if let c = Sparkline.change(s.history) {
                    Text("\(s.range ?? "7d") \(Fmt.pct(c, signed: true))").font(.caption2.weight(.semibold))
                        .foregroundStyle(c >= 0 ? Color.green : Color.red)
                }
            }
        }
    }
}

struct LargeView: View {
    let s: Summary, entry: SummaryEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Header(entry: entry)
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Fmt.usd(s.totalTvlUsd, compact: true)).font(.system(size: 28, weight: .bold, design: .rounded)).lineLimit(1)
                    Text("\(Fmt.pct(s.combinedApr)) APR").font(.subheadline.weight(.semibold))
                        .foregroundStyle((s.combinedApr ?? 0) < 0 ? Color.red : Color.green)
                }
                Spacer()
                RangeCounts(inRange: s.inRangeCount, outOfRange: s.outOfRangeCount)
            }
            Sparkline(points: s.history).frame(height: 34)
            Divider()
            // out of range first, then low health, then the biggest
            ForEach(Array(s.positionsByAttention.prefix(5))) { p in
                Link(destination: DeepLink.position(p.id)) { WidgetPositionRow(p: p) }
            }
            Spacer(minLength: 0)
        }
    }
}

struct WidgetPositionRow: View {
    let p: Position
    var body: some View {
        HStack(spacing: 8) {
            StatusIcon(p: p)
            VStack(alignment: .leading, spacing: 0) {
                Text(p.name).font(.caption.weight(.semibold)).lineLimit(1)
                Text(p.isOutOfRange ? "Out of range · \(p.protocolName)" : "\(p.protocolName) · \(p.chain)")
                    .font(.caption2).lineLimit(1)
                    .foregroundStyle(p.isOutOfRange ? Color.red : Color.secondary)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.usd(p.valueUsd, compact: true)).font(.caption.weight(.semibold).monospacedDigit())
                Text(Fmt.pct(p.apr)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3).padding(.horizontal, 6)
        .background(p.isOutOfRange ? Color.red.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct StatusIcon: View {
    let p: Position
    var body: some View {
        Group {
            if p.type == .lp {
                Image(systemName: p.isOutOfRange ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(p.isOutOfRange ? Color.red : Color.green)
            } else if p.healthFactor != nil {
                Image(systemName: "heart.fill").foregroundStyle(HealthText.color(p.healthFactor))
            } else {
                Image(systemName: "circle.fill").font(.system(size: 6)).foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .frame(width: 16)
    }
}

/// "LP Tools" and, when the data is old or LP Tools couldn't be reached, how old it is
struct Header: View {
    let entry: SummaryEntry
    var body: some View {
        HStack(spacing: 4) {
            Text("LP Tools").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let s = entry.summary, entry.isStale || entry.problem != nil {
                Image(systemName: "clock.badge.exclamationmark").font(.caption2)
                Text(s.updatedAt, style: .relative).font(.caption2).lineLimit(1)
            }
        }
        .foregroundStyle(Color.orange)
    }
}

/// "5 ✓  1 ⚠" with the out-of-range count in a red pill
struct RangeCounts: View {
    let inRange: Int, outOfRange: Int
    var body: some View {
        HStack(spacing: 6) {
            Label("\(inRange)", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
            if outOfRange > 0 {
                Label("\(outOfRange)", systemImage: "exclamationmark.triangle.fill")
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.red, in: Capsule())
                    .foregroundStyle(Color.white)
            }
        }
        .font(.caption.weight(.bold))
        .labelStyle(.titleAndIcon)
    }
}

struct Sparkline: View {
    let points: [HistoryPoint]
    static func change(_ pts: [HistoryPoint]) -> Double? {
        guard let a = pts.first?.tvlUsd, let b = pts.last?.tvlUsd, pts.count > 1, a != 0 else { return nil }
        return (b - a) / a
    }
    var body: some View {
        if points.count < 2 {
            Text("History builds up as LP Tools runs").font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let vals = points.map(\.tvlUsd), lo = vals.min() ?? 0, hi = vals.max() ?? 1, pad = max((hi - lo) * 0.1, 0.01)
            let up = (Sparkline.change(points) ?? 0) >= 0
            Chart(points) { p in
                AreaMark(x: .value("t", p.t), yStart: .value("lo", lo - pad), yEnd: .value("v", p.tvlUsd))
                    .foregroundStyle(LinearGradient(colors: [(up ? Color.green : Color.red).opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("t", p.t), y: .value("v", p.tvlUsd))
                    .foregroundStyle(up ? Color.green : Color.red)
                    .interpolationMethod(.monotone)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: (lo - pad)...(hi + pad))
        }
    }
}

struct NotSetUpView: View {
    let problem: String?
    let compact: Bool
    var body: some View {
        if compact {
            Label("LP Tools", systemImage: "desktopcomputer")
        } else {
            VStack(spacing: 6) {
                Image(systemName: "desktopcomputer").font(.title2).foregroundStyle(.secondary)
                Text(problem ?? "Open LP Tools to connect").font(.caption).multilineTextAlignment(.center)
            }
        }
    }
}

// MARK: - Lock Screen (monochrome: symbols carry the warning)

struct RectangularView: View {
    let s: Summary
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: s.outOfRangeCount > 0 ? "exclamationmark.triangle.fill" : "checkmark.circle")
                Text("LP Tools").font(.caption2.weight(.semibold))
            }
            .widgetAccentable()
            Text(Fmt.usd(s.totalTvlUsd, compact: true)).font(.headline).lineLimit(1)
            Text(s.outOfRangeCount > 0 ? "\(s.outOfRangeCount) out of range" : "\(Fmt.pct(s.combinedApr)) APR · all in range")
                .font(.caption2).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CircularView: View {
    let s: Summary
    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: s.outOfRangeCount > 0 ? "exclamationmark.triangle.fill" : "checkmark")
                    .font(.caption.weight(.bold))
                    .widgetAccentable()
                Text(s.outOfRangeCount > 0 ? "\(s.outOfRangeCount)" : Fmt.usd(s.totalTvlUsd, compact: true))
                    .font(s.outOfRangeCount > 0 ? Font.title3.weight(.bold) : Font.system(size: 11, weight: .semibold))
                    .minimumScaleFactor(0.5).lineLimit(1)
            }
            .padding(4)
        }
    }
}

struct InlineView: View {
    let s: Summary
    var body: some View {
        Text("LP \(Fmt.usd(s.totalTvlUsd, compact: true)) · \(s.outOfRangeCount > 0 ? "⚠ \(s.outOfRangeCount) out" : "✓ in range")")
    }
}

// MARK: - Previews (sample data)

private let sample = MockData.summary()
private var sampleAllIn: Summary {
    var s = MockData.summary()
    s.outOfRangeCount = 0
    s.positions = s.positions.map { var p = $0; if p.type == .lp { p.inRange = true }; return p }
    return s
}
private var staleEntry: SummaryEntry {
    SummaryEntry(date: .now, summary: MockData.summary(now: .now.addingTimeInterval(-3 * 3600)), problem: "Can't reach your PC")
}

#Preview("Small", as: .systemSmall) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: sample)
    SummaryEntry(date: .now, summary: sampleAllIn)
    staleEntry
}
#Preview("Medium", as: .systemMedium) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: sample)
    SummaryEntry(date: .now, summary: sampleAllIn)
}
#Preview("Large", as: .systemLarge) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: sample)
    staleEntry
}
#Preview("Lock Screen", as: .accessoryRectangular) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: sample)
    SummaryEntry(date: .now, summary: sampleAllIn)
}
#Preview("Circular", as: .accessoryCircular) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: sample)
    SummaryEntry(date: .now, summary: sampleAllIn)
}
#Preview("Not set up", as: .systemSmall) { LPToolsWidget() } timeline: {
    SummaryEntry(date: .now, summary: nil, problem: "Open the app to connect")
}
