import SwiftUI

/// 四個分頁：專注（計時器）、任務（今日待辦）、統計（總覽＋帳本）、設定。
struct MainTabView: View {
    let ownerEmail: String
    @State private var selection: Tab

    enum Tab: String, Hashable {
        case focus, tasks, stats, settings
    }

    init(ownerEmail: String) {
        self.ownerEmail = ownerEmail
        let defaults = UserDefaults.standard
        let launch = defaults.string(forKey: "tab") ?? ""

        // 兼容舊的啟動參數：-tab insights / ledger 都會導到「統計」的對應分段。
        var resolved: Tab
        switch launch {
        case "tasks", "task":
            resolved = .tasks
        case "stats":
            resolved = .stats
        case "settings":
            resolved = .settings
        case "ledger":
            resolved = .stats
            if defaults.string(forKey: "statsSection") == nil {
                defaults.set("ledger", forKey: "statsSection")
            }
        case "insights":
            resolved = .stats
            if defaults.string(forKey: "statsSection") == nil {
                defaults.set("overview", forKey: "statsSection")
            }
        default:
            resolved = .focus
        }
        _selection = State(initialValue: resolved)
    }

    var body: some View {
        TabView(selection: $selection) {
            FocusView(ownerEmail: ownerEmail)
                .tabItem { Label("專注", systemImage: "timer") }
                .tag(Tab.focus)

            TasksView(ownerEmail: ownerEmail)
                .tabItem { Label("任務", systemImage: "checklist") }
                .tag(Tab.tasks)

            StatsView(ownerEmail: ownerEmail)
                .tabItem { Label("統計", systemImage: "chart.bar.xaxis") }
                .tag(Tab.stats)

            SettingsView(ownerEmail: ownerEmail)
                .tabItem { Label("設定", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .toolbarBackground(Palette.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}
