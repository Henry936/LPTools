import SwiftUI
import Charts
import LPToolsKit

/// Total value or Combined APR over the chosen range (a toggle rather than two y-axes, so each keeps its own scale).
struct HistoryCard: View {
    @Environment(AppModel.self) private var model
    let summary: Summary
    @State private var metric: Metric = .tvl
    @State private var selected: HistoryPoint?

    enum Metric: String, CaseIterable, Identifiable { case tvl = "Value", apr = "APR"; var id: String { rawValue } }

    var body: some View {
        Card {
            HStack {
                Picker("Show", selection: $metric) {
                    ForEach(Metric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 150)
                Spacer()
                if let change { Text(change).font(.caption.weight(.semibold)).foregroundStyle(changeUp ? Color.green : Color.red) }
            }
            HistoryChart(points: summary.history, metric: metric, selected: $selected)
                .frame(height: 190)
            Picker("Range", selection: Binding(get: { model.range }, set: { r in Task { await model.setRange(r) } })) {
                ForEach(HistoryRange.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var values: [Double] { summary.history.compactMap { metric == .tvl ? Optional($0.tvlUsd) : $0.apr } }
    private var changeUp: Bool { (values.last ?? 0) >= (values.first ?? 0) }
    /// Change over the range: +$1.2k (+0.4%) for value, +0.31 pts for APR
    private var change: String? {
        guard let a = values.first, let b = values.last, values.count > 1 else { return nil }
        if metric == .apr { return "\(b >= a ? "+" : "−")\(abs((b - a) * 100).formatted(.number.precision(.fractionLength(2)))) pts" }
        let pct = a != 0 ? (b - a) / a : 0
        return "\(b >= a ? "+" : "−")\(Fmt.usd(abs(b - a), compact: true)) (\(Fmt.pct(pct, signed: true)))"
    }
}

struct HistoryChart: View {
    let points: [HistoryPoint]
    let metric: HistoryCard.Metric
    @Binding var selected: HistoryPoint?

    private func value(_ p: HistoryPoint) -> Double? { metric == .tvl ? Optional(p.tvlUsd) : p.apr.map { $0 * 100 } }

    var body: some View {
        let pts = points.filter { value($0) != nil }
        if pts.count < 2 {
            ContentUnavailableView("Not enough history yet", systemImage: "chart.xyaxis.line",
                                   description: Text("LP Tools saves a point every 15 minutes while it's running."))
        } else {
            let vals = pts.compactMap(value), lo = vals.min() ?? 0, hi = vals.max() ?? 1, pad = max((hi - lo) * 0.15, abs(hi) * 0.002, 0.01)
            Chart {
                ForEach(pts) { p in
                    AreaMark(x: .value("Time", p.t), yStart: .value("Base", lo - pad), yEnd: .value(metric.rawValue, value(p) ?? 0))
                        .foregroundStyle(LinearGradient(colors: [.accentColor.opacity(0.3), .accentColor.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", p.t), y: .value(metric.rawValue, value(p) ?? 0))
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
                if let s = selected, let v = value(s) {
                    RuleMark(x: .value("Time", s.t)).foregroundStyle(.secondary.opacity(0.4))
                    PointMark(x: .value("Time", s.t), y: .value(metric.rawValue, v))
                        .foregroundStyle(Color.accentColor)
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            VStack(spacing: 1) {
                                Text(metric == .tvl ? Fmt.usd(v, compact: true) : "\(v.formatted(.number.precision(.fractionLength(2))))%").font(.caption.weight(.semibold))
                                Text(s.t, format: .dateTime.month(.abbreviated).day().hour().minute()).font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(6).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        }
                }
            }
            .chartYScale(domain: (lo - pad)...(hi + pad))
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine()
                    AxisValueLabel {
                        if let d = v.as(Double.self) { Text(metric == .tvl ? Fmt.usd(d, compact: true) : "\(d.formatted(.number.precision(.fractionLength(1))))%") }
                    }
                }
            }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { g in
                                guard let frame = proxy.plotFrame else { return }
                                let x = g.location.x - geo[frame].origin.x
                                if let date: Date = proxy.value(atX: x) {
                                    selected = pts.min { abs($0.t.timeIntervalSince(date)) < abs($1.t.timeIntervalSince(date)) }
                                }
                            }
                            .onEnded { _ in selected = nil })
                }
            }
        }
    }
}

#Preview {
    HistoryCard(summary: MockData.summary())
        .environment(AppModel(preview: MockData.summary()))
        .padding()
        .background(Color(.systemGroupedBackground))
}
