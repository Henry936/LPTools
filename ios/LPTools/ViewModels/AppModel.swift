import Foundation
import Observation
import WidgetKit
import LPToolsKit

/// The app's state: the latest summary for the chosen chart range, loading and error state. Shows the cached
/// summary straight away, then refreshes from LP Tools on your computer.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable { case idle, loading, failed(String) }

    private(set) var summary: Summary?
    private(set) var phase: Phase = .idle
    private(set) var range: HistoryRange

    private let service: SummaryService
    private var started = false

    init(service: SummaryService = SummaryService(), preview: Summary? = nil) {
        self.service = service
        self.range = HistoryRange(rawValue: UserDefaults.standard.string(forKey: "chartRange") ?? "") ?? .week
        self.summary = preview
    }

    var isConfigured: Bool { service.settings.demoMode || service.settings.isConfigured }
    var isDemo: Bool { service.settings.demoMode }
    var errorMessage: String? {
        if case .failed(let m) = phase { return m }
        return nil
    }
    var isLoading: Bool { phase == .loading }

    func start() async {
        guard !started else { return }
        started = true
        summary = summary ?? service.cached(range: range)
        await refresh()
    }

    func refresh() async {
        guard isConfigured else { phase = .failed(LPError.notConfigured.errorDescription ?? ""); return }
        phase = .loading
        do {
            summary = try await service.load(range: range)
            phase = .idle
            WidgetCenter.shared.reloadAllTimelines() // the widgets pick up what was just saved (doesn't count against their budget while the app is open)
        } catch {
            phase = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    func setRange(_ r: HistoryRange) async {
        guard r != range else { return }
        range = r
        UserDefaults.standard.set(r.rawValue, forKey: "chartRange")
        if let cached = service.cached(range: r) { summary = cached } // show the saved chart for this range while loading
        await refresh()
    }

    /// After Settings change: forget what was shown and load again
    func reload() async {
        summary = service.cached(range: range)
        await refresh()
        WidgetCenter.shared.reloadAllTimelines() // new address, token or demo mode: the widgets follow
    }

    func positions(_ filter: PositionFilter) -> [Position] {
        (summary?.positions ?? []).filter { filter.matches($0) }.sorted { $0.valueUsd > $1.valueUsd }
    }

    var attention: [Position] { (summary?.positions ?? []).filter(\.needsAttention).sorted { $0.valueUsd > $1.valueUsd } }
}

enum PositionFilter: String, CaseIterable, Identifiable {
    case all = "All", lp = "LP", lend = "Lend", loop = "Loop", other = "Other"
    var id: String { rawValue }
    func matches(_ p: Position) -> Bool {
        switch self {
        case .all: true
        case .lp: p.type == .lp || p.type == .vault
        case .lend: p.type == .lend
        case .loop: p.type == .loop
        case .other: [.stake, .pendle, .curve, .other].contains(p.type)
        }
    }
}
