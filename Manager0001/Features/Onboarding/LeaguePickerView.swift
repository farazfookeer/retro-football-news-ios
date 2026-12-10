import SwiftUI

/// Step 1 of the picker: choose a league.
struct LeaguePickerView: View {
    var onPick: (String) -> Void
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(LeagueInfo.all.enumerated()), id: \.element.code) { index, league in
                let count = app.followed.filter { $0.leagueCode == league.code }.count
                let leagueName = league.name
                let country = league.country
                let spoken = count > 0 ? L("\(leagueName), \(country), \(count) selected") : "\(leagueName), \(country)"
                Button {
                    ClickSound.play()
                    onPick(league.code)
                } label: {
                    HStack(spacing: 8) {
                        Text(league.code)
                            .font(CMFont.metaBold)
                            .foregroundStyle(CM.select)
                            .frame(width: 40, alignment: .leading)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(league.name).font(CMFont.bodyBold).foregroundStyle(CM.ink)
                            Text(league.country).font(CMFont.small).foregroundStyle(CM.dim)
                        }
                        Spacer(minLength: 0)
                        if count > 0 {
                            Text(L("\(count) selected")).font(CMFont.small).foregroundStyle(CM.select)
                        }
                        // Hand-drawn pointer, not a system symbol.
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 0))
                            p.addLine(to: CGPoint(x: 8, y: 6))
                            p.addLine(to: CGPoint(x: 0, y: 12))
                            p.closeSubpath()
                        }
                        .fill(CM.dim)
                        .frame(width: 8, height: 12)
                        .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .background(index % 2 == 1 ? CM.rowAlt : CM.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spoken)
            }
        }
    }
}
