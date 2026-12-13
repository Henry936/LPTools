import SwiftUI
import LPToolsKit

struct PositionDetailView: View {
    let position: Position

    var body: some View {
        let p = position
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(p.name).font(.title2.weight(.bold))
                    Text("\(p.protocolName) · \(p.chain) · \(p.type.label)\(p.staked == true ? " · staked" : "")").foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 18) {
                        Text(Fmt.usd(p.valueUsd)).font(.system(size: 30, weight: .bold, design: .rounded))
                        Text(Fmt.pct(p.apr) + " APR").font(.title3.weight(.semibold))
                            .foregroundStyle((p.apr ?? 0) < 0 ? Color.red : Color.green)
                    }
                    .padding(.top, 4)
                }
                .padding(.vertical, 4)
            }

            if p.type == .lp, let lo = p.rangeLower, let hi = p.rangeUpper {
                Section("Range") {
                    HStack {
                        InRangeBadge(inRange: p.inRange ?? true)
                        Spacer()
                        if let d = p.edgeDistance { Text("\(Fmt.pct(d)) from the nearest edge").font(.caption).foregroundStyle(.secondary) }
                        else if p.inRange == false, let cur = p.currentPrice { Text(cur > hi ? "Price above the range" : "Price below the range").font(.caption).foregroundStyle(.red) }
                    }
                    if let bar = RangeBar(p, height: 10) { bar.padding(.vertical, 6) }
                    LabeledContent("Lower", value: Fmt.price(lo))
                    LabeledContent("Current", value: Fmt.price(p.currentPrice))
                    LabeledContent("Upper", value: Fmt.price(hi))
                    if let unit = p.priceUnit { Text("Prices in \(unit)").font(.caption).foregroundStyle(.secondary) }
                }
            }

            if p.collateralUsd != nil || p.healthFactor != nil || p.leverage != nil {
                Section(p.type == .loop ? "Loop" : "Balance") {
                    if let c = p.collateralUsd { LabeledContent(p.type == .loop ? "Collateral" : "Deposited", value: Fmt.usd(c)) }
                    if let d = p.debtUsd, d > 0 { LabeledContent("Debt", value: Fmt.usd(d)) }
                    if let lev = p.leverage { LabeledContent("Leverage", value: Fmt.multiple(lev)) }
                    if p.type == .loop { LabeledContent("Net APR", value: Fmt.pct(p.netApr)) }
                    if p.healthFactor != nil || p.type == .loop {
                        LabeledContent("Health factor") { HealthText(p.healthFactor).font(.body.weight(.semibold)) }
                        if p.type == .loop {
                            Text("Net APR = (collateral × (lending APY + its native yield) − debt × borrow APY) ÷ your net balance, the same as LP Tools.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Details") {
                if let u = p.unclaimedUsd, u > 0 { LabeledContent("Unclaimed rewards", value: Fmt.usd(u)) }
                if let w = p.wallet { LabeledContent("Wallet", value: Fmt.shortAddress(w)) }
                LabeledContent("Type", value: p.type.label)
                Text(p.id).font(.caption2.monospaced()).foregroundStyle(.tertiary).textSelection(.enabled)
            }
        }
        .navigationTitle(p.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("LP in range") { NavigationStack { PositionDetailView(position: MockData.position(.lp)) } }
#Preview("LP out of range") { NavigationStack { PositionDetailView(position: MockData.position(.lp, outOfRange: true)) } }
#Preview("Loop") { NavigationStack { PositionDetailView(position: MockData.position(.loop)) }.preferredColorScheme(.dark) }
