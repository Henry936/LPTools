import WidgetKit
import LPToolsKit

struct SummaryEntry: TimelineEntry {
    let date: Date
    let summary: Summary?
    /// Why the data shown isn't fresh (LP Tools unreachable, not set up…); nil when it was just fetched
    var problem: String? = nil

    /// Data older than an hour is marked in the widget
    var isStale: Bool { summary.map { date.timeIntervalSince($0.updatedAt) > 3600 } ?? true }
}

/// Shows the cached summary straight away (written by the app or an earlier widget refresh), then tries LP Tools on
/// your computer for a fresh one. Asks to refresh again in 20 minutes; iOS decides exactly when, within its budget
/// (roughly 40–70 refreshes a day for a widget you look at). The app also asks for a refresh whenever it loads new data.
struct Provider: TimelineProvider {
    static let refreshEvery: TimeInterval = 20 * 60
    private let service = SummaryService()

    func placeholder(in context: Context) -> SummaryEntry {
        SummaryEntry(date: .now, summary: MockData.summary())
    }

    func getSnapshot(in context: Context, completion: @escaping (SummaryEntry) -> Void) {
        // the widget gallery: your data if there is some saved, otherwise the sample
        let cached = service.cached(range: .week) ?? service.cache.newest()?.0
        completion(SummaryEntry(date: .now, summary: context.isPreview ? (cached ?? MockData.summary()) : cached))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SummaryEntry>) -> Void) {
        Task {
            let entry = await load()
            completion(Timeline(entries: [entry], policy: .after(Date.now.addingTimeInterval(Self.refreshEvery))))
        }
    }

    private func load() async -> SummaryEntry {
        do {
            // 7 days: the medium widget's sparkline
            return SummaryEntry(date: .now, summary: try await service.load(range: .week))
        } catch {
            let cached = service.cached(range: .week) ?? service.cache.newest()?.0
            let why = (error as? LPError) == .notConfigured ? "Open the app to connect" : "Can't reach your PC"
            return SummaryEntry(date: .now, summary: cached, problem: why)
        }
    }
}
