import SafariServices
import SwiftUI

/// Top of the view tree: onboarding or the game window, with the floating overlays above.
struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays

    var body: some View {
        @Bindable var app = app
        GeometryReader { geo in
            ZStack {
                CM.background.ignoresSafeArea()
                Group {
                    if settings.onboarded {
                        ShellView()
                    } else {
                        OnboardingView()
                    }
                }
                .accessibilityHidden(overlays.messageBox != nil || overlays.modal != nil)
                OverlayLayer(size: geo.size)
                if settings.scanlines {
                    ScanlineOverlay().ignoresSafeArea()
                }
            }
            .coordinateSpace(name: shellSpace)
        }
        .fullScreenCover(item: Binding(
            get: { app.safariURL.map(SafariTarget.init) },
            set: { app.safariURL = $0?.url }
        )) { target in
            SafariView(url: target.url).ignoresSafeArea()
        }
    }
}

private struct SafariTarget: Identifiable {
    var url: URL
    var id: String { url.absoluteString }
}

/// Original articles always open in SFSafariViewController. Article bodies never enter the app.
struct SafariView: UIViewControllerRepresentable {
    var url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredBarTintColor = UIColor(red: 0.04, green: 0.08, blue: 0.25, alpha: 1)
        controller.preferredControlTintColor = .white
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

/// Popup menus, message boxes, modal panels and the processing box.
struct OverlayLayer: View {
    var size: CGSize
    @Environment(OverlayCenter.self) private var overlays

    var body: some View {
        ZStack {
            if let modal = overlays.modal {
                Color.black.opacity(0.55).ignoresSafeArea()
                    .onTapGesture { overlays.modal = nil }
                ModalPanel(model: modal) { overlays.modal = nil }
                    .padding(12)
                    .frame(maxHeight: size.height * 0.86)
            }
            if let popup = overlays.popup {
                PopupMenuPanel(state: popup, bounds: size) { overlays.popup = nil }
            }
            if let processing = overlays.processing {
                Color.black.opacity(0.45).ignoresSafeArea()
                ProcessingBox(step: processing.step, progress: processing.progress)
                    .padding(24)
            }
            if let box = overlays.messageBox {
                Color.black.opacity(0.55).ignoresSafeArea()
                MessageBox(model: box) { overlays.messageBox = nil }
                    .padding(24)
            }
        }
    }
}

/// The game window with its chrome: title strip, top bar, club header, content, bottom strip and status bar.
struct ShellView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        GeometryReader { geo in
            let short = geo.size.height < 700
            GameWindow(
                title: "\(AppName.title()) - \(app.screen.title)",
                dateText: Wording.gameDate(Date()),
                primaryHex: app.headerTeam?.primaryHex
            ) {
                VStack(spacing: 0) {
                    TopBar(
                        canGoBack: app.canGoBack,
                        canGoForward: app.canGoForward,
                        back: { app.back() },
                        forward: { app.forward() },
                        quickTitle: L("Options"),
                        quickAction: { app.go(.settings) }
                    ) {
                        ClubSwitcher()
                    }
                    if let team = app.headerTeam {
                        ClubHeader(
                            name: team.displayName(classic: settings.classicNames),
                            code: team.code,
                            founded: team.founded,
                            primaryHex: team.primaryHex,
                            secondaryHex: team.secondaryHex,
                            managerLine: app.managerLine(for: team),
                            isNew: settings.classicNames && !team.inClassicDatabase,
                            compact: short
                        )
                    }
                }
            } content: {
                ScreenContent()
                    .id(app.screen)
            } footer: {
                VStack(spacing: 0) {
                    if settings.isOffline { OfflineBar() }
                    BottomStrip()
                    StatusBar(
                        dateText: Wording.gameDate(Date()),
                        editionText: app.editionMeta,
                        onContinue: { app.continueToNext() },
                        onRefresh: { app.refresh() }
                    )
                }
            }
        }
        // The system edge-swipe back gesture keeps working underneath the bevel Back button.
        .simultaneousGesture(
            DragGesture(minimumDistance: 30, coordinateSpace: .global).onEnded { value in
                if value.startLocation.x < 24, value.translation.width > 70, abs(value.translation.height) < 60 {
                    app.back()
                }
            }
        )
        .accessibilityAction(.escape) { app.back() }
    }
}

/// "Club: Liverpool ▾": favourites, L("All favourites") and the way back to the picker.
struct ClubSwitcher: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let followed = app.followed
        let activeName = app.activeTeam.map { $0.displayName(classic: settings.classicNames) } ?? L("All favourites")
        var items: [PopupItem] = [
            PopupItem(id: "heading", title: L("Favourites \(followed.count) of \(AppSettings.maxFavourites)"), isHeading: true)
        ]
        for team in followed {
            items.append(
                PopupItem(
                    id: "club:\(team.slug)",
                    title: team.displayName(classic: settings.classicNames),
                    isSelected: settings.activeClub == team.slug,
                    swatchHex: team.primaryHex,
                    showsNewTag: settings.classicNames && !team.inClassicDatabase
                )
            )
        }
        items.append(PopupItem(id: "all", title: L("All favourites"), isSelected: settings.activeClub == nil))
        items.append(PopupItem(id: "pick", title: L("Select league and club...")))
        return PopupMenuButton(label: L("Club: \(activeName)"), items: items, expands: true) { id in
            if id == "all" {
                app.setActiveClub(nil)
            } else if id == "pick" {
                app.go(.picker)
            } else if id.hasPrefix("club:") {
                app.setActiveClub(String(id.dropFirst(5)))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Custom bottom strip of bevel buttons for the main screens, scrollable on narrow phones.
struct BottomStrip: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(Screen.cycle, id: \.self) { screen in
                        BevelButton(title: screen.stripTitle, selected: app.screen == screen) {
                            app.go(screen)
                        }
                        .id(screen)
                    }
                }
                .padding(3)
                .frame(minWidth: 0, maxWidth: .infinity)
            }
            .background(CM.deep)
            .onChange(of: app.screen) { _, new in
                if Screen.cycle.contains(new) { proxy.scrollTo(new, anchor: .center) }
            }
        }
    }
}

struct ScreenContent: View {
    @Environment(AppState.self) private var app

    var body: some View {
        switch app.screen {
        case .inbox: InboxView()
        case .gossip: GossipView()
        case .leagueNews: LeagueNewsView()
        case .fixtures: FixturesView()
        case .results: ResultsView()
        case .tables: LeagueTablesView()
        case .sources: SourcesView()
        case .settings: SettingsView()
        case .aiSettings: AISettingsView()
        case .teamColours: TeamColoursView()
        case .picker: ClubPickerScreen()
        case .addFeed: AddFeedView()
        case .gallery: DesignGallery()
        case .message(let link): MessageDetailView(link: link)
        }
    }
}

/// Reads whether there is room for two panes (iPad and other wide layouts).
struct WideLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isWideLayout: Bool {
        get { self[WideLayoutKey.self] }
        set { self[WideLayoutKey.self] = newValue }
    }
}

/// Club colours darkened into panel tints for the club screens (Fixtures, Results).
enum ClubTint {
    static func row(_ hex: String?) -> Color? {
        guard let hex, let rgb = RGB(hex: hex) else { return nil }
        return Color(hexString: mix(rgb, amount: 0.30).hexString)
    }

    static func alt(_ hex: String?) -> Color? {
        guard let hex, let rgb = RGB(hex: hex) else { return nil }
        return Color(hexString: mix(rgb, amount: 0.22).hexString)
    }

    /// Blends the club colour into the game's deep navy so white text always stays readable.
    private static func mix(_ rgb: RGB, amount: Double) -> RGB {
        let base = RGB(r: 0.07, g: 0.11, b: 0.30)
        let tinted = RGB(
            r: base.r + (rgb.r - base.r) * amount,
            g: base.g + (rgb.g - base.g) * amount,
            b: base.b + (rgb.b - base.b) * amount
        )
        // Very light club colours are held down so the tint never gets too pale for white text.
        return Contrast.ratio(.white, tinted) >= 7 ? tinted : tinted.darkened(by: 0.35)
    }
}
