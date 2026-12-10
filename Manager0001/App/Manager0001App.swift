import SwiftData
import SwiftUI

@main
struct Manager0001App: App {
    @State private var app = AppState.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(app.settings)
                .environment(app.overlays)
                .modelContainer(app.container)
                // Dark game screen always: system light mode is ignored for the main UI.
                .preferredColorScheme(.dark)
                // Dynamic Type is supported up to a cap that keeps the tables usable.
                .dynamicTypeSize(.xSmall ... .xxLarge)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        app.refreshIfDue()
                    }
                    if phase == .background {
                        RefreshScheduler.schedule(settings: app.settings)
                    }
                }
        }
        .backgroundTask(.appRefresh(RefreshScheduler.taskIdentifier)) {
            await AppState.shared.backgroundRefresh()
        }
    }
}
