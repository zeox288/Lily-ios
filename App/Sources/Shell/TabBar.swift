import SwiftUI

extension AppTab {
    /// The tabs in the bar's capsule, Search having a circle of its own
    static let pages: [AppTab] = [.home, .explore, .library]

    var title: LocalizedStringResource {
        switch self {
        case .home: "الرئيسية"
        case .explore: "استكشاف"
        case .library: "المكتبة"
        case .history: "السجل"
        case .search: "بحث"
        }
    }

    func icon(selected: Bool) -> Icon {
        switch self {
        case .home: selected ? .home : .homeOutline
        case .explore: .explore
        case .library: .library
        case .history: .history
        case .search: .search
        }
    }
}

struct TabBar: View {
    static let height: CGFloat = 56
    static let compactSize: CGFloat = 48
    static let margin: CGFloat = 20
    static let spacing: CGFloat = 10
    private static let railWidth: CGFloat = 88
    private static let railItem: CGFloat = 60

    let tab: AppTab
    var rail = false

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Namespace private var glass

    var body: some View {
        if rail {
            VStack(spacing: 6) {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(AppTab.pages + [.search], id: \.self) { item($0).frame(height: Self.railItem) }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                AccountButton(inline: true)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
            .frame(width: Self.railWidth)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .background { theme.panel.ignoresSafeArea() }
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(-1)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        } else if Self.shown(on: tab, in: app) {
            let compact = app.navigation(for: tab).compact
            GlassEffectContainer(spacing: Self.spacing) {
                HStack(spacing: Self.spacing) {
                    if compact {
                        let page = tab == .search ? app.searchedFrom : tab
                        circle(page, size: Self.compactSize, id: "tabs") {
                            if page == tab { app.navigation(for: tab).compact = false } else { select(page) }
                        }
                        Spacer(minLength: 0)
                    } else {
                        HStack(spacing: 0) {
                            ForEach(AppTab.pages, id: \.self) { item($0) }
                        }
                        .padding(4)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .glassEffectID("tabs", in: glass)
                    }
                    circle(.search, size: compact ? Self.compactSize : Self.height, id: "search") { select(.search) }
                }
            }
            .buttonStyle(.plain)
            .frame(height: Self.height)
            .padding(.horizontal, Self.margin)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .animation(Theme.normal, value: compact)
        }
    }

    private func circle(_ page: AppTab, size: CGFloat, id: String, action: @escaping () -> Void) -> some View {
        let selected = page == tab
        return Button(action: action) {
            IconView(icon: page.icon(selected: selected), colour: selected ? theme.accent : theme.text)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .glassEffect(.regular.interactive(), in: Circle())
        .glassEffectID(id, in: glass)
        .accessibilityLabel(Text(plain: page.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func item(_ page: AppTab) -> some View {
        let selected = page == tab
        let colour = selected ? theme.accent : theme.text
        let shape = rail ? AnyShape(.rect(cornerRadius: 16)) : AnyShape(Capsule())
        return Button { select(page) } label: {
            VStack(spacing: 2) {
                IconView(icon: page.icon(selected: selected), colour: colour)
                Text(plain: page.title)
                    .scaledFont(10, weight: .semibold)
                    .foregroundStyle(colour)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if selected { shape.fill(theme.ink.opacity(0.1)) }
            }
            .contentShape(shape)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func select(_ target: AppTab) {
        if target == tab {
            app.navigation(for: target).routes.removeAll()
        } else {
            app.tab = target
        }
    }

    static func isRail(_ sizeClass: UserInterfaceSizeClass?) -> Bool {
        sizeClass == .regular && Fold.isPad
    }

    static func shown(on tab: AppTab, in app: AppModel) -> Bool {
        !app.hasHinge && !(tab == .search && app.isSearching)
    }
}