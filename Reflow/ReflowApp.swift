import SwiftData
import SwiftUI
import TipKit

@main
struct ReflowApp: App {
    @State private var auth = AuthService()
    @State private var ai = AIService()
    @AppStorage("appearance") private var appearance = "system"
    private let container: ModelContainer

    init() {
        let schema = Schema([
            AppUser.self,
            FocusTask.self,
            FocusSession.self,
            Interruption.self,
            LedgerEntry.self,
            WeeklyReport.self
        ])
        do {
            container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)])
        } catch {
            fatalError("無法建立 SwiftData 容器：\(error)")
        }

        try? Tips.configure([
            .displayFrequency(.immediate),
            .datastoreLocation(.applicationDefault)
        ])
    }

    private var preferredScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(auth)
                .environment(ai)
                .tint(Palette.accent)
                .preferredColorScheme(preferredScheme)
        }
        .modelContainer(container)
    }
}
