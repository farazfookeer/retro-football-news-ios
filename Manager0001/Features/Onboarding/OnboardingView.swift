import SwiftUI

/// First run: league picker, then club picker, then primary club, then optional AI setup.
/// "Skip, use sample data" loads the bundled sample instead.
struct OnboardingView: View {
    enum Step: Int { case league, clubs, primary, ai }

    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var step: Step = .league
    @State private var leagueCode = "ENG"

    private var stepTitle: String {
        switch step {
        case .league: return "Select Clubs to Monitor"
        case .clubs: return "Select Clubs to Monitor"
        case .primary: return "Primary Club"
        case .ai: return "AI Scout"
        }
    }

    var body: some View {
        @Bindable var settings = settings
        GameWindow(title: "Manager 00/01 - \(stepTitle)", dateText: Wording.gameDate(Date()), primaryHex: app.primaryTeam?.primaryHex) {
            HStack(spacing: 3) {
                BevelButton(title: "Back") { goBack() }.disabled(step == .league)
                Text("Step \(step.rawValue + 1) of 4")
                    .font(CMFont.metaBold)
                    .foregroundStyle(CM.select)
                    .frame(maxWidth: .infinity)
                BevelButton(title: step == .ai ? "Finish" : "Next", tint: .green) { goNext() }
                    .disabled(step == .league)
            }
            .padding(3)
            .background(CM.deep)
        } content: {
            VStack(spacing: 0) {
                switch step {
                case .league:
                    SectionBar(title: "Step 1: choose a league", meta: "Premier League, La Liga, Serie A, Bundesliga, Ligue 1")
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            intro("Welcome. Pick up to 5 clubs from Europe's top five leagues. News, gossip, fixtures, results and tables follow the clubs you choose.")
                            LeaguePickerView { code in
                                leagueCode = code
                                step = .clubs
                            }
                            HStack(spacing: 6) {
                                BevelButton(title: "Skip, use sample data") {
                                    app.loadSampleData()
                                    app.finishOnboarding()
                                }
                                if !app.followed.isEmpty {
                                    BevelButton(title: "Next", tint: .green) { step = .primary }
                                }
                            }
                            .padding(8)
                        }
                    }
                    .background(CM.panel)
                case .clubs:
                    SectionBar(title: "Step 2: tick your clubs", meta: app.matchDataMeta)
                    TeamPickerView(leagueCode: $leagueCode)
                case .primary:
                    SectionBar(title: "Step 3: your primary club", meta: "Sets the header colours and widgets")
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            intro("Choose your primary club and enter your name for the manager line.")
                            ForEach(Array(app.followed.enumerated()), id: \.element.slug) { index, team in
                                Button {
                                    ClickSound.play()
                                    app.makePrimary(team.slug)
                                } label: {
                                    HStack(spacing: 8) {
                                        ClubBadge(code: team.code, founded: team.founded, primaryHex: team.primaryHex, secondaryHex: team.secondaryHex, size: 36)
                                        Text(team.displayName(classic: settings.classicNames))
                                            .font(CMFont.bodyBold)
                                            .foregroundStyle(index == 0 ? .black : CM.ink)
                                        Spacer(minLength: 0)
                                        Text(index == 0 ? "Primary" : app.positionText(for: team))
                                            .font(CMFont.small)
                                            .foregroundStyle(index == 0 ? .black : CM.dim)
                                    }
                                    .padding(.horizontal, 8)
                                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                    .background(index == 0 ? CM.select : (index % 2 == 1 ? CM.rowAlt : CM.row))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(index == 0 ? .isSelected : [])
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Manager name").font(CMFont.metaBold).foregroundStyle(CM.ink)
                                SunkenField(placeholder: "Your name", text: $settings.managerName, autocapitalise: true)
                            }
                            .padding(8)
                        }
                    }
                    .background(CM.panel)
                case .ai:
                    SectionBar(title: "Step 4: AI scout (optional)", meta: app.availability == .available ? "On-device AI ready" : "Optional")
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(app.availability.message)
                                .font(CMFont.bodyBold)
                                .foregroundStyle(app.availability == .available ? CM.good : CM.ink)
                            Text("The AI scout writes a short gossip report from the stories the app has fetched. It is always labelled as AI-written and links back to its sources.")
                                .font(CMFont.body)
                                .foregroundStyle(CM.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(Prompts.privacyNote)
                                .font(CMFont.meta)
                                .foregroundStyle(CM.dim)
                                .fixedSize(horizontal: false, vertical: true)
                            if app.availability != .available {
                                Text("Without on-device AI you can add your own key for Anthropic, OpenAI, Gemini or an OpenAI-compatible endpoint. Everything else works without it.")
                                    .font(CMFont.meta)
                                    .foregroundStyle(CM.dim)
                                    .fixedSize(horizontal: false, vertical: true)
                                BevelButton(title: "Finish and add my own key...") {
                                    app.finishOnboarding()
                                    app.go(.aiSettings)
                                }
                            }
                            BevelButton(title: "Finish", tint: .green) { app.finishOnboarding() }
                        }
                        .padding(10)
                    }
                    .background(CM.panel)
                }
            }
        } footer: {
            StatusBar(
                dateText: Wording.gameDate(Date()),
                editionText: "Favourites \(app.followed.count) of \(AppSettings.maxFavourites)",
                onContinue: { goNext() },
                onRefresh: { app.refresh() }
            )
        }
        .onAppear { app.loadTablesForPicker() }
    }

    private func intro(_ text: String) -> some View {
        Text(text)
            .font(CMFont.body)
            .foregroundStyle(CM.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(8)
    }

    private func goBack() {
        switch step {
        case .league: break
        case .clubs: step = .league
        case .primary: step = .clubs
        case .ai: step = .primary
        }
    }

    private func goNext() {
        switch step {
        case .league:
            step = .clubs
        case .clubs:
            guard !app.followed.isEmpty else {
                overlays.alert(title: "Manager 00/01", text: "Tick at least one club to monitor, or go back and use the sample data.")
                return
            }
            step = .primary
        case .primary:
            step = .ai
        case .ai:
            app.finishOnboarding()
        }
    }
}

/// The picker reopened from the club switcher ("Select league and club...").
struct ClubPickerScreen: View {
    @Environment(AppState.self) private var app
    @State private var leagueCode = "ENG"

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: "Select Clubs to Monitor", meta: app.matchDataMeta)
            TeamPickerView(leagueCode: $leagueCode)
        }
        .onAppear { leagueCode = app.headerTeam?.leagueCode ?? "ENG" }
    }
}

#Preview("Onboarding") {
    PreviewShell { OnboardingView() }
}
