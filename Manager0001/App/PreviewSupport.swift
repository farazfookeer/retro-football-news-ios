import SwiftData
import SwiftUI

/// Wraps a view with everything it needs to render in a preview: an in-memory store filled
/// with the bundled sample data.
struct PreviewShell<Content: View>: View {
    @State private var app: AppState
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        let suite = UserDefaults(suiteName: "preview-\(UUID().uuidString)") ?? .standard
        let state = AppState(container: AppState.makeContainer(inMemory: true), settings: AppSettings(defaults: suite), secrets: InMemorySecretStore())
        state.loadSampleData()
        state.settings.onboarded = true
        _app = State(initialValue: state)
        self.content = content
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CM.background.ignoresSafeArea()
                content()
                OverlayLayer(size: geo.size)
            }
            .coordinateSpace(name: shellSpace)
        }
        .environment(app)
        .environment(app.settings)
        .environment(app.overlays)
        .preferredColorScheme(.dark)
    }
}

#Preview("Shell") {
    PreviewShell { ShellView() }
}
