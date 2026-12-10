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

    private var stripColours: [Color] {
        let base = RGB(hex: snapshot.primaryHex) ?? RGB(r: 0.11, g: 0.18, b: 0.47)
        return [Color(hexString: base.hexString), Color(hexString: base.darkened(by: 0.3).hexString)]
    }

    private var stripInk: Color {
        Contrast.headerText(primaryHex: snapshot.primaryHex) == .white ? .white : .black
    }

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
        formatter.locale = Locale(identifier: "en_GB")
        if !hasTime { formatter.timeZone = TimeZone(identifier: "UTC") }
        formatter.dateFormat = hasTime ? "EEE d MMM, HH:mm" : "EEE d MMM"
        return formatter.string(from: date) + (hasTime ? "" : ", time TBC")
    }

    static func confidenceColour(_ value: String) -> Color {
        switch value {
        case "Strong": return CM.strong
        case "Mixed": return CM.mixed
        default: return CM.thin
        }
    }
}
