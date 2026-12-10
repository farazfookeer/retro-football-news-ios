import SwiftUI

/// Shared look for settings groups.
struct SettingsGroup<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(CMFont.metaBold)
                .foregroundStyle(CM.select)
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .padding(.horizontal, 8)
                .background(CM.deep)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                content()
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CM.row)
        }
    }
}

struct SettingsNote: View {
    var text: String

    var body: some View {
        Text(text)
            .font(CMFont.small)
            .foregroundStyle(CM.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Manage clubs, names, refresh times, notifications, AI, calendars and the optional touches.
struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var adjustmentTeam: String?
    @State private var adjustmentPoints = -3
    @State private var adjustmentReason = ""

    var body: some View {
        @Bindable var settings = settings
        let followedCount = app.followed.count
        let maxFavourites = AppSettings.maxFavourites
        VStack(spacing: 0) {
            SectionBar(title: L("Settings"), meta: L("Favourites \(followedCount) of \(maxFavourites)"))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    SettingsGroup(title: L("Manager")) {
                        SunkenField(placeholder: L("Your name"), text: $settings.managerName, autocapitalise: true)
                    }
                    clubsGroup
                    SettingsGroup(title: L("Names and colours")) {
                        BevelCheckbox(label: L("Classic 2001/02 names"), isOn: settings.classicNames) { settings.classicNames.toggle() }
                        SettingsNote(text: L("Only the names are classic. Every club is always shown in the league it plays in today. Clubs that were not in the 2001/02 database keep their modern name with a NEW tag."))
                        BevelButton(title: L("Team colours and classic names...")) { app.go(.teamColours) }
                    }
                    SettingsGroup(title: L("Refresh times")) {
                        timeRow(L("Morning edition"), minutes: $settings.morningMinutes)
                        timeRow(L("Evening edition"), minutes: $settings.eveningMinutes)
                        SettingsNote(text: L("iOS decides exactly when a background refresh runs, so these are treated as no earlier than. Press and hold Continue to refresh at any time."))
                    }
                    SettingsGroup(title: L("Notifications")) {
                        notifyBox(L("Edition ready"), isOn: settings.notifyEdition) { settings.notifyEdition.toggle() }
                        notifyBox(L("Matchday, 3 hours before kick-off"), isOn: settings.notifyMatchday) { settings.notifyMatchday.toggle() }
                        notifyBox(L("Result in"), isOn: settings.notifyResult) { settings.notifyResult.toggle() }
                        notifyBox(L("Big rumour about your primary club"), isOn: settings.notifyBigRumour) { settings.notifyBigRumour.toggle() }
                    }
                    SettingsGroup(title: L("AI scout")) {
                        Text(app.availability.message).font(CMFont.meta).foregroundStyle(CM.ink)
                        BevelCheckbox(label: L("Assistant Manager's morning briefing"), isOn: settings.briefingEnabled) { settings.briefingEnabled.toggle() }
                        BevelButton(title: L("AI provider and key...")) { app.go(.aiSettings) }
                    }
                    calendarsGroup
                    adjustmentsGroup
                    SettingsGroup(title: L("Optional touches")) {
                        BevelCheckbox(label: L("CRT scanline overlay"), isOn: settings.scanlines) { settings.scanlines.toggle() }
                        BevelCheckbox(label: L("Mouse-click sound on buttons"), isOn: settings.clickSound) { settings.clickSound.toggle() }
                    }
                    SettingsGroup(title: L("App")) {
                        #if DEBUG
                        BevelButton(title: "Design gallery...") { app.go(.gallery) }
                        #endif
                        BevelButton(title: L("Reset app data...")) {
                            overlays.confirm(
                                title: L("Reset app data"),
                                text: L("This removes your clubs, stored news, match data, settings and AI keys from this iPhone. It cannot be undone."),
                                okTitle: L("Reset")
                            ) {
                                app.resetAppData()
                            }
                        }
                        let name = AppName.title()
                        SettingsNote(text: L("\(name) is a working title that follows the current season. News comes from public feeds and opens at the publisher. Match data comes from openfootball (public domain). No club crests or league logos are used."))
                    }
                }
            }
            .background(CM.panel)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
        }
    }

    private var clubsGroup: some View {
        SettingsGroup(title: L("Clubs monitored")) {
            if app.followed.isEmpty {
                SettingsNote(text: L("No clubs selected."))
            }
            ForEach(Array(app.followed.enumerated()), id: \.element.slug) { index, team in
                let shortName = team.shortName
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color(hexString: team.primaryHex))
                        .frame(width: 12, height: 12)
                        .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(team.displayName(classic: settings.classicNames))
                            .font(CMFont.metaBold)
                            .foregroundStyle(CM.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(index == 0 ? L("Primary club") : app.positionText(for: team))
                            .font(CMFont.small)
                            .foregroundStyle(index == 0 ? CM.select : CM.dim)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 2)
                    smallButton("▲", label: L("Move \(shortName) up")) { app.moveFavourite(team.slug, by: -1) }
                        .disabled(index == 0)
                    smallButton("▼", label: L("Move \(shortName) down")) { app.moveFavourite(team.slug, by: 1) }
                        .disabled(index == app.followed.count - 1)
                    smallButton(L("Remove"), label: L("Stop monitoring \(shortName)")) { app.toggleFollow(team.slug) }
                }
                .frame(minHeight: 44)
            }
            BevelButton(title: L("Select league and club...")) { app.go(.picker) }
            SettingsNote(text: L("The first club is your primary club: it sets the default header colours and the widgets."))
        }
    }

    private var calendarsGroup: some View {
        SettingsGroup(title: L("Club fixture calendars")) {
            SettingsNote(text: L("Paste a club's official calendar address (.ics or webcal) to add its cup and European fixtures. Calendars give fixtures reliably; scores appear only if the club adds them."))
            ForEach(app.followed, id: \.slug) { team in
                Text(team.displayName(classic: settings.classicNames)).font(CMFont.metaBold).foregroundStyle(CM.ink)
                SunkenField(
                    placeholder: "https://...ics",
                    text: Binding(
                        get: { team.calendarURL ?? "" },
                        set: { value in
                            team.calendarURL = value.trimmingCharacters(in: .whitespaces).isEmpty ? nil : value
                            app.saveTeamEdits()
                        }
                    ),
                    keyboard: .URL
                )
            }
            if app.followed.isEmpty { SettingsNote(text: L("Select a club first.")) }
        }
    }

    private var adjustmentsGroup: some View {
        SettingsGroup(title: L("Points adjustments")) {
            SettingsNote(text: L("Official deductions or awards for this season. A club with one shows an asterisk and the reason under its table."))
            let list = settings.adjustments.filter { $0.season == app.season }
            ForEach(list) { adjustment in
                HStack {
                    Text("\(app.displayName(adjustment.teamSlug)): \(adjustment.points > 0 ? "+" : "")\(adjustment.points). \(adjustment.reason)")
                        .font(CMFont.meta)
                        .foregroundStyle(CM.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 2)
                    smallButton(L("Remove"), label: L("Remove adjustment")) {
                        settings.adjustments = settings.adjustments.filter { $0 != adjustment }
                        app.reload()
                    }
                }
            }
            PopupMenuButton(
                label: adjustmentTeam.map { app.displayName($0) } ?? L("Choose club"),
                items: app.teams.filter { $0.leagueCode == app.tablesLeague }.map { PopupItem(id: $0.slug, title: $0.displayName(classic: settings.classicNames), isSelected: adjustmentTeam == $0.slug) },
                expands: true
            ) { adjustmentTeam = $0 }
            let leagueName = LeagueInfo.name(for: app.tablesLeague)
            SettingsNote(text: L("Clubs listed are from \(leagueName), the league last opened on the Tables screen."))
            let signed = adjustmentPoints > 0 ? "+\(adjustmentPoints)" : "\(adjustmentPoints)"
            HStack(spacing: 4) {
                smallButton("-", label: L("Fewer points")) { adjustmentPoints -= 1 }
                Text(L("\(signed) points"))
                    .font(CMFont.metaBold)
                    .foregroundStyle(CM.ink)
                    .frame(minWidth: 90)
                smallButton("+", label: L("More points")) { adjustmentPoints += 1 }
            }
            SunkenField(placeholder: L("Reason"), text: $adjustmentReason, autocapitalise: true)
            BevelButton(title: L("Add adjustment")) {
                guard let slug = adjustmentTeam, let team = app.team(slug), adjustmentPoints != 0 else {
                    overlays.alert(title: L("Points adjustments"), text: L("Choose a club and a number of points other than zero."))
                    return
                }
                var all = settings.adjustments
                all.append(PointsAdjustment(league: team.leagueCode, season: app.season, teamSlug: slug, points: adjustmentPoints, reason: adjustmentReason.isEmpty ? L("Official adjustment") : adjustmentReason))
                settings.adjustments = all
                adjustmentReason = ""
                app.reload()
            }
        }
    }

    private func smallButton(_ title: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            ClickSound.play()
            action()
        } label: {
            Text(title)
        }
        .buttonStyle(BevelButtonStyle(minHeight: 44, horizontalPadding: 10, font: CMFont.smallBold))
        .accessibilityLabel(label)
    }

    private func timeRow(_ label: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 4) {
            Text(label).font(CMFont.meta).foregroundStyle(CM.ink)
            Spacer(minLength: 2)
            smallButton("-", label: L("\(label) earlier")) { minutes.wrappedValue = (minutes.wrappedValue - 15 + 1440) % 1440 }
            Text(AppSettings.timeText(minutes: minutes.wrappedValue))
                .font(CMFont.bodyBold)
                .monospacedDigit()
                .foregroundStyle(CM.select)
                .frame(minWidth: 58)
            smallButton("+", label: L("\(label) later")) { minutes.wrappedValue = (minutes.wrappedValue + 15) % 1440 }
        }
    }

    private func notifyBox(_ label: String, isOn: Bool, toggle: @escaping () -> Void) -> some View {
        BevelCheckbox(label: label, isOn: isOn) {
            let turningOn = !isOn
            toggle()
            if turningOn {
                Task {
                    let granted = await LocalNotifier.requestPermission()
                    if !granted {
                        overlays.alert(title: L("Notifications"), text: L("Notifications are turned off for this app. Allow them in the iPhone's Settings to receive this."))
                    }
                }
            }
        }
    }
}

#Preview("Settings") {
    PreviewShell { SettingsView() }
}
