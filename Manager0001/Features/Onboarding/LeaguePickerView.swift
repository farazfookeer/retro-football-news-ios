import SwiftUI

/// Step 1 of the picker: choose a league.
struct LeaguePickerView: View {
    var onPick: (String) -> Void
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(LeagueInfo.all.enumerated()), id: \.element.code) { index, league in
                let count = app.followed.filter { $0.leagueCode == league.code }.count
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
                            Text("\(count) selected").font(CMFont.small).foregroundStyle(CM.select)
                        }
                        Text("▶").font(.custom("Verdana", fixedSize: 10)).foregroundStyle(CM.dim)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .background(index % 2 == 1 ? CM.rowAlt : CM.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(league.name), \(league.country)\(count > 0 ? ", \(count) selected" : "")")
            }
        }
    }
}
