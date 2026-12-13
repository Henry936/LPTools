import SwiftUI
import LPToolsKit

struct PositionsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var filter: PositionFilter = .all

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.positionsPath) {
            List {
                Section {
                    Picker("Type", selection: $filter) {
                        ForEach(PositionFilter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if filter == .all {
                    // grouped by type, the groups with something to look at first
                    ForEach(groups) { g in
                        Section {
                            ForEach(g.items) { p in NavigationLink(value: p) { PositionRow(position: p) } }
                        } header: {
                            HStack { Text(g.type.label); Spacer(); Text(Fmt.usd(g.items.reduce(0) { $0 + $1.valueUsd }, compact: true)) }
                        }
                    }
                } else {
                    Section {
                        ForEach(model.positions(filter)) { p in NavigationLink(value: p) { PositionRow(position: p) } }
                    }
                }
            }
            .overlay {
                if model.summary == nil && !model.isLoading {
                    ContentUnavailableView("No positions", systemImage: "tray", description: Text(model.errorMessage ?? "Connect to LP Tools in Settings."))
                } else if model.summary != nil && model.positions(filter).isEmpty {
                    ContentUnavailableView("Nothing here", systemImage: "tray", description: Text("No \(filter.rawValue) positions right now."))
                }
            }
            .refreshable { await model.refresh() }
            .navigationTitle("Positions")
            .navigationDestination(for: Position.self) { PositionDetailView(position: $0) }
        }
    }

    private struct Group: Identifiable { let type: PositionType; let items: [Position]; var id: PositionType { type } }

    private var groups: [Group] {
        let all = model.positions(.all)
        let order: [PositionType] = [.lp, .vault, .loop, .lend, .stake, .pendle, .curve, .other]
        return order.compactMap { t in
            let items = all.filter { $0.type == t }.sorted { a, b in
                a.needsAttention != b.needsAttention ? a.needsAttention : a.valueUsd > b.valueUsd
            }
            return items.isEmpty ? nil : Group(type: t, items: items)
        }
    }
}

struct PositionRow: View {
    let position: Position

    var body: some View {
        let p = position
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text("\(p.protocolName) · \(p.chain)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Fmt.usd(p.valueUsd)).font(.subheadline.weight(.semibold).monospacedDigit())
                    Text(Fmt.pct(p.apr)).font(.caption.monospacedDigit())
                        .foregroundStyle((p.apr ?? 0) < 0 ? Color.red : Color.green)
                }
            }
            if let bar = RangeBar(p) {
                HStack(spacing: 8) {
                    bar
                    InRangeBadge(inRange: p.inRange ?? true)
                }
            }
            if p.type == .loop || p.type == .lend, p.healthFactor != nil || p.leverage != nil {
                HStack(spacing: 12) {
                    if let lev = p.leverage { Text("\(Fmt.multiple(lev)) leverage") }
                    if p.type == .loop { Text("net \(Fmt.pct(p.netApr))") }
                    if p.healthFactor != nil { HStack(spacing: 3) { Text("health"); HealthText(p.healthFactor) } }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .listRowBackground(p.isOutOfRange ? Color.red.opacity(0.08) : nil)
    }
}

#Preview("Positions") {
    PositionsView()
        .environment(AppModel(preview: MockData.summary()))
        .environment(Router())
}

#Preview("Rows") {
    List {
        PositionRow(position: MockData.position(.lp))
        PositionRow(position: MockData.position(.lp, outOfRange: true))
        PositionRow(position: MockData.position(.loop))
        PositionRow(position: MockData.position(.pendle))
    }
}
