import SwiftUI
import YTMCore

struct TabRoot<Content: View>: View {
    let tab: AppTab
    let transition: Namespace.ID
    let content: Content

    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var topRoom: CGFloat = 0

    init(tab: AppTab, transition: Namespace.ID, @ViewBuilder content: () -> Content) {
        self.tab = tab
        self.transition = transition
        self.content = content()
    }

    var body: some View {
        let navigation = app.navigation(for: tab)
        let home = tab == .home
        let ownBar = home || tab == .search
        let rail = TabBar.isRail(sizeClass)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if rail { TabBar(tab: tab, rail: true) }
                stack(navigation: navigation, home: home, ownBar: ownBar, rail: rail)
            }
            if rail { MiniPlayer(tab: tab, transition: transition, docked: true) }
        }
        .modifier(UnderNowPlaying())
    }

    private func stack(navigation: TabNavigation, home: Bool, ownBar: Bool, rail: Bool) -> some View {
        @Bindable var navigation = navigation
        return NavigationStack(path: $navigation.routes) {
            content
                .modifier(BarRoom(tab: tab))
                .toolbar {
                    if !ownBar, !rail {
                        ToolbarItem(placement: .topBarTrailing) { AccountButton() }
                    }
                }
                .toolbarVisibility(ownBar ? .hidden : .automatic, for: .navigationBar)
                .overlay(alignment: .topTrailing) {
                    if home, !rail {
                        AccountButton(inline: true)
                            .padding(.trailing, Metrics.pagePadding)
                            .accessibilitySortPriority(1)
                    }
                }
                .safeAreaPadding(.top, topRoom)
                .navigationDestination(for: Route.self) { route in
                    Group {
                        switch route {
                        case .history:
                            HistoryScreen()
                        case .downloads:
                            DownloadsScreen()
                        case .yourFiles:
                            YourFilesScreen()
                        case .releaseRadar:
                            ReleaseRadarScreen()
                        case .replay:
                            ReplayScreen()
                        case .folder(let id):
                            FolderScreen(id: id)
                        case .localPlaylist(let id):
                            LocalPlaylistScreen(id: id)
                        default:
                            PageScreen(route: route)
                        }
                    }
                    .modifier(BarRoom(tab: tab))
                }
        }
        .onGeometryChange(for: CGFloat.self) { [home] in
            home ? max(0, Metrics.pagePadding - $0.safeAreaInsets.top) : 0
        } action: { topRoom = $0 }
        .environment(\.tabNavigation, navigation)
        .overlay(alignment: .bottom) { ToastView() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !rail {
                VStack(spacing: 0) {
                    MiniPlayer(tab: tab, transition: transition)
                    TabBar(tab: tab)
                }
            }
        }
    }
}

private struct UnderNowPlaying: ViewModifier {
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content.environment(\.offPage, app.nowPlayingShown)
    }
}

private struct BarRoom: ViewModifier {
    let tab: AppTab

    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        let player = MiniPlayer.shown(on: tab, in: app) ? MiniPlayer.room : 0
        let bar = TabBar.shown(on: tab, in: app) ? TabBar.height : 0
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: TabBar.isRail(sizeClass) ? 0 : player + bar)
            }
            .toolbarVisibility(app.hasHinge ? .automatic : .hidden, for: .tabBar)
    }
}