import SwiftUI

@main
struct BangCuuChuongApp: App {
    @State private var progress = ProgressStore()
    @State private var settings = SettingsStore()
    @State private var challenges = ChallengeStore()

    init() {
        UserDefaults.standard.register(defaults: [Prefs.soundOn: true, Prefs.voiceOn: true])
        TipJar.shared.start()
        #if DEBUG
        DemoLog.begin()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(progress)
                .environment(settings)
                .environment(challenges)
                .preferredColorScheme(.light)
                .tint(Theme.ink)
        }
    }
}

enum Route: Hashable {
    case learn
    case table(Int)
    case practice(preset: Int?)
    case achievements
    case ranking
    case board(table: Int, weekly: Bool)
    case support
}

struct RootView: View {
    @State private var path: [Route] = []
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        NavigationStack(path: $path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .learn: LearnListView()
                    case .table(let n): TableDetailView(table: n)
                    case .practice(let preset): PracticeSetupView(preset: preset)
                    case .achievements: AchievementsView()
                    case .ranking: RankingHubView()
                    case .board(let table, let weekly): RankingView(table: table, weekly: weekly)
                    case .support: SupportView()
                    }
                }
        }
        #if DEBUG
        .onAppear(perform: applyDemoLaunchArguments)
        #endif
    }

    #if DEBUG
    /// Dùng khi chụp màn hình: -route learn|table5|practice|achievements, -demoProgress.
    private func applyDemoLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demoProgress") { progress.seedDemo() }
        guard let i = args.firstIndex(of: "-route"), i + 1 < args.count else { return }
        let value = args[i + 1]
        if value == "learn" { path = [.learn] }
        if value == "achievements" { path = [.achievements] }
        if value == "practice" { path = [.practice(preset: nil)] }
        if value == "support" { path = [.support] }
        if value == "ranking" {
            path = [.ranking]
            if let j = args.firstIndex(of: "-rankTable"), j + 1 < args.count, let n = Int(args[j + 1]) {
                path.append(.board(table: n, weekly: !args.contains("-allTime")))
            }
            if let j = args.firstIndex(of: "-autoOpenBoard"), j + 1 < args.count, let n = Int(args[j + 1]) {
                Task {
                    try? await Task.sleep(for: .milliseconds(3200))
                    path.append(.board(table: n, weekly: true))
                }
            }
        }
        if value.hasPrefix("table"), let n = Int(value.dropFirst(5)) { path = [.learn, .table(n)] }
    }
    #endif
}
