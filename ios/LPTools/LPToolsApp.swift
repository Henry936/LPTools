import SwiftUI
import LPToolsKit

@main
struct LPToolsApp: App {
    @State private var model = AppModel()
    @State private var router = Router()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(router)
                .onOpenURL { router.open($0, positions: model.summary?.positions ?? []) }
                .onChange(of: model.summary?.updatedAt) { router.resolvePending(model.summary?.positions ?? []) }
                .task { await model.start() }
        }
    }
}

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(Router.Tab.dashboard)
            PositionsView()
                .tabItem { Label("Positions", systemImage: "list.bullet.rectangle") }
                .tag(Router.Tab.positions)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Router.Tab.settings)
        }
    }
}

/// Tabs and the Positions navigation path; also handles lptools:// links from the widgets:
/// lptools://dashboard, lptools://positions, lptools://position/<id> (id percent-encoded)
@Observable
final class Router {
    enum Tab: Hashable { case dashboard, positions, settings }
    var tab: Tab = .dashboard
    var positionsPath = NavigationPath()

    func open(_ url: URL, positions: [Position]) {
        guard url.scheme == "lptools" else { return }
        switch url.host() {
        case "positions":
            tab = .positions; positionsPath = NavigationPath()
        case "position":
            let id = url.path().dropFirst().removingPercentEncoding ?? ""
            tab = .positions; positionsPath = NavigationPath()
            pendingPositionId = id
            resolvePending(positions)
        case "settings":
            tab = .settings
        default:
            tab = .dashboard
        }
    }

    /// A widget opened a position before the app had its data: open it once the data arrives
    private var pendingPositionId: String?
    func resolvePending(_ positions: [Position]) {
        guard let id = pendingPositionId, let p = positions.first(where: { $0.id == id }) else { return }
        pendingPositionId = nil
        positionsPath = NavigationPath()
        positionsPath.append(p)
    }

    func show(_ p: Position) {
        tab = .positions
        positionsPath = NavigationPath()
        positionsPath.append(p)
    }
}
