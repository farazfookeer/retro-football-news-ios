import BackgroundTasks
import Foundation
import UIKit

/// Schedules the twice-daily background refresh. iOS decides the real run time, so the user's two
/// refresh times are treated as "no earlier than".
enum RefreshScheduler {
    static var taskIdentifier: String {
        (Bundle.main.bundleIdentifier ?? "manager0001") + ".refresh"
    }

    /// The next of the two daily refresh times after `now`.
    static func nextRefreshDate(after now: Date, morningMinutes: Int, eveningMinutes: Int, calendar: Calendar = .current) -> Date {
        let startOfDay = calendar.startOfDay(for: now)
        var candidates: [Date] = []
        for dayOffset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: startOfDay) else { continue }
            for minutes in [morningMinutes, eveningMinutes] {
                if let date = calendar.date(byAdding: .minute, value: minutes, to: day) { candidates.append(date) }
            }
        }
        return candidates.filter { $0 > now }.min() ?? now.addingTimeInterval(12 * 3600)
    }

    static func schedule(settings: AppSettings, now: Date = Date()) {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = nextRefreshDate(after: now, morningMinutes: settings.morningMinutes, eveningMinutes: settings.eveningMinutes)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Background AI runs only when charging or above 30% battery; otherwise it waits for the next app open.
    @MainActor
    static func batteryAllowsBackgroundAI() -> Bool {
        let device = UIDevice.current
        let wasMonitoring = device.isBatteryMonitoringEnabled
        device.isBatteryMonitoringEnabled = true
        defer { device.isBatteryMonitoringEnabled = wasMonitoring }
        switch device.batteryState {
        case .charging, .full: return true
        case .unplugged: return device.batteryLevel > 0.30
        default: return device.batteryLevel < 0 ? true : device.batteryLevel > 0.30
        }
    }
}
