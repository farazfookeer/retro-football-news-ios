import SwiftUI
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot
    var isPlaceholder: Bool
}

/// Reads the snapshot the app wrote to the shared app group after its last refresh.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: .placeholder, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        // The app reloads the timelines after every refresh; this is only a fallback.
        let next = Date().addingTimeInterval(6 * 3600)
        completion(Timeline(entries: [entry()], policy: .after(next)))
    }

    private func entry() -> SnapshotEntry {
        if let snapshot = WidgetSnapshot.load() {
            return SnapshotEntry(date: Date(), snapshot: snapshot, isPlaceholder: false)
        }
        return SnapshotEntry(date: Date(), snapshot: .placeholder, isPlaceholder: true)
    }
}

/// Square, bevelled widget frame with a club-coloured title strip, matching the app.
struct WidgetFrame<Content: View>: View {
    var title: String
    var snapshot: WidgetSnapshot
    @ViewBuilder var content: () -> Content

    private var palette: HeaderPalette { Contrast.headerPalette(primaryHex: snapshot.primaryHex) }
    private var stripColours: [Color] { palette.colours }
    private var stripInk: Color { palette.ink }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.custom("Verdana-Bold", size: 11))
                    .foregroundStyle(stripInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text(snapshot.clubCode)
                    .font(.custom("Verdana-Bold", size: 10))
                    .foregroundStyle(stripInk)
            }
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(LinearGradient(colors: stripColours, startPoint: .top, endPoint: .bottom))
            content()
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .bevel(raised: true, light: Color(hex: 0x6C82D8), dark: .black)
        .containerBackground(for: .widget) { CM.panel }
    }
}

enum WidgetText {
    static func day(_ date: Date, hasTime: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.locale
        if !hasTime { formatter.timeZone = TimeZone(identifier: "UTC") }
        formatter.dateFormat = hasTime ? "EEE d MMM, HH:mm" : "EEE d MMM"
        let day = formatter.string(from: date)
        return hasTime ? day : L("\(day), time TBC")
    }

    /// The stored rating is English ("Strong", "Mixed", "Thin"); this is the word to show.
    static func confidenceLabel(_ value: String) -> String {
        switch value {
        case "Strong": return L("Strong")
        case "Mixed": return L("Mixed")
        default: return L("Thin")
        }
    }

    static func confidenceColour(_ value: String) -> Color {
        switch value {
        case "Strong": return CM.strong
        case "Mixed": return CM.mixed
        default: return CM.thin
        }
    }
}
