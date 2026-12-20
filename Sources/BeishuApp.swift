import SwiftUI

@main
struct BeishuApp: App {
    @StateObject private var store = Store.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.colorScheme)
                .onAppear {
                    store.load()
                    if ProcessInfo.processInfo.arguments.contains("-demo") {
                        store.seedDemo()
                    }
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .background || phase == .inactive {
                        store.save()
                    }
                }
        }
    }
}

/// 根视图：iOS 用 TabView，macOS 用侧边栏导航
struct RootView: View {
    @EnvironmentObject private var store: Store
    @State private var tab: TabKind = {
        // CI 截图支持：launch 参数 -tab library / review / settings
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-tab"), idx + 1 < args.count,
           let t = TabKind(rawValue: args[idx + 1]) {
            return t
        }
        return .home
    }()

    var body: some View {
        ZStack {
            AuroraBackground()
                .ignoresSafeArea()

            if store.glowOn {
                ParticleCanvas()
                    .ignoresSafeArea()
            }

            #if os(macOS)
            NavigationSplitView {
                List {
                    ForEach(TabKind.allCases) { t in
                        Button {
                            tab = t
                        } label: {
                            Label(t.title, systemImage: t.icon)
                                .foregroundColor(t == tab ? .accentColor : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .navigationTitle("背书帮手")
                .listStyle(.sidebar)
            } detail: {
                detailView
                    .navigationTitle(tab.title)
            }
            #else
            TabView(selection: $tab) {
                HomeView()
                    .tabItem { Label(TabKind.home.title, systemImage: TabKind.home.icon) }
                    .tag(TabKind.home)
                LibraryView()
                    .tabItem { Label(TabKind.library.title, systemImage: TabKind.library.icon) }
                    .tag(TabKind.library)
                ReviewView()
                    .tabItem { Label(TabKind.review.title, systemImage: TabKind.review.icon) }
                    .tag(TabKind.review)
                SettingsView()
                    .tabItem { Label(TabKind.settings.title, systemImage: TabKind.settings.icon) }
                    .tag(TabKind.settings)
            }
            #endif
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch tab {
        case .home:
            HomeView()
        case .library:
            LibraryView()
        case .review:
            ReviewView()
        case .settings:
            SettingsView()
        }
    }
}

enum TabKind: String, CaseIterable, Identifiable {
    case home, library, review, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: return "首页"
        case .library: return "课程库"
        case .review: return "复习"
        case .settings: return "设置"
        }
    }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .library: return "books.vertical.fill"
        case .review: return "brain.head.profile"
        case .settings: return "gearshape.fill"
        }
    }
}
