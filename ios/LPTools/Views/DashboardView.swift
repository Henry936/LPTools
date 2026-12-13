import SwiftUI
import LPToolsKit

struct DashboardView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let s = model.summary {
                        if let e = model.errorMessage { ErrorBanner(message: e) }
                        TotalsCard(summary: s)
                        RangeStatusCard(summary: s) { router.tab = .positions }
                        HistoryCard(summary: s)
                        if !model.attention.isEmpty { AttentionCard(positions: model.attention) { router.show($0) } }
                        UpdatedFooter(date: s.updatedAt, demo: model.isDemo)
                    } else if model.isLoading {
                        ProgressView("Loading your positions…").padding(.top, 80)
                    } else if !model.isConfigured {
                        EmptyStateView(title: "Connect to LP Tools", message: "Add the address and token from LP Tools on your computer (tray menu → Phone & widget access), or turn on demo mode to look around.",
                                       systemImage: "desktopcomputer", action: ("Open Settings", { router.tab = .settings }))
                    } else {
                        EmptyStateView(title: "Couldn't load", message: model.errorMessage ?? "Pull down to try again.",
                                       systemImage: "exclamationmark.triangle", action: ("Try again", { Task { await model.refresh() } }))
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .refreshable { await model.refresh() }
            .navigationTitle("LP Tools")
            .toolbar {
                if model.isLoading && model.summary != nil { ToolbarItem(placement: .topBarTrailing) { ProgressView() } }
            }
            .background(Color(.systemGroupedBackground))
        }
    }
}

// MARK: - Cards

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct TotalsCard: View {
    let summary: Summary
    var body: some View {
        Card {
            Text("Total value").font(.subheadline).foregroundStyle(.secondary)
            Text(Fmt.usd(summary.totalTvlUsd))
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6).lineLimit(1)
                .contentTransition(.numericText())
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Combined APR").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.pct(summary.combinedApr)).font(.title3.weight(.semibold))
                        .foregroundStyle((summary.combinedApr ?? 0) < 0 ? Color.red : Color.green)
                }
                if let y = summary.yearlyUsd {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Earning").font(.caption).foregroundStyle(.secondary)
                        Text("\(Fmt.usd(y / 365, compact: true))/day").font(.title3.weight(.semibold))
                    }
                }
            }
        }
    }
}

struct RangeStatusCard: View {
    let summary: Summary
    var onTap: () -> Void
    var body: some View {
        let out = summary.outOfRangeCount, total = summary.inRangeCount + out
        Button(action: onTap) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: out > 0 ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.title)
                        .foregroundStyle(out > 0 ? Color.orange : Color.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(out > 0 ? "\(out) LP position\(out == 1 ? "" : "s") out of range" : total > 0 ? "All LP positions in range" : "No LP positions")
                            .font(.headline)
                        Text("\(summary.inRangeCount) in range · \(out) out of range").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    RangeCountBadge(inRange: summary.inRangeCount, outOfRange: out)
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

/// "5 ✓ / 1 ⚠" as two coloured pills
struct RangeCountBadge: View {
    let inRange: Int, outOfRange: Int
    var body: some View {
        HStack(spacing: 4) {
            Label("\(inRange)", systemImage: "checkmark").padding(.horizontal, 8).padding(.vertical, 4)
                .background(.green.opacity(0.18), in: Capsule()).foregroundStyle(.green)
            if outOfRange > 0 {
                Label("\(outOfRange)", systemImage: "exclamationmark.triangle.fill").padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.red.opacity(0.18), in: Capsule()).foregroundStyle(.red)
            }
        }
        .font(.caption.weight(.semibold))
        .labelStyle(.titleAndIcon)
    }
}

struct AttentionCard: View {
    let positions: [Position]
    var onSelect: (Position) -> Void
    var body: some View {
        Card {
            Label("Needs attention", systemImage: "bell.badge").font(.headline).foregroundStyle(.orange)
            ForEach(positions) { p in
                Button { onSelect(p) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(p.isOutOfRange ? "Out of range · \(p.protocolName)" : "Health \(Fmt.multiple(p.healthFactor).dropLast()) · \(p.protocolName)")
                                .font(.caption).foregroundStyle(p.isOutOfRange || p.isLowHealth ? Color.red : Color.secondary)
                        }
                        Spacer()
                        Text(Fmt.usd(p.valueUsd, compact: true)).font(.subheadline.monospacedDigit())
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if p.id != positions.last?.id { Divider() }
            }
        }
    }
}

struct UpdatedFooter: View {
    let date: Date
    let demo: Bool
    var body: some View {
        VStack(spacing: 2) {
            (Text("Updated ") + Text(date, style: .relative) + Text(" ago"))
            if demo { Text("Demo data · turn off in Settings").foregroundStyle(.orange) }
        }
        .font(.footnote).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

struct ErrorBanner: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "wifi.exclamationmark")
            .font(.footnote)
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct EmptyStateView: View {
    let title: String, message: String, systemImage: String
    var action: (String, () -> Void)?
    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        } actions: {
            if let action { Button(action.0, action: action.1).buttonStyle(.borderedProminent) }
        }
        .padding(.top, 60)
    }
}

#Preview("Dashboard") {
    DashboardView()
        .environment(AppModel(preview: MockData.summary()))
        .environment(Router())
}

#Preview("Dashboard, dark") {
    DashboardView()
        .environment(AppModel(preview: MockData.summary(range: .month)))
        .environment(Router())
        .preferredColorScheme(.dark)
}
