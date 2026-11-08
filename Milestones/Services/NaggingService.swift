//
//  NaggingService.swift
//  Milestones
//
//  Nagging: a real alarm, every few minutes after the reminder, until you write today's entry (amber line 032.3).
//
//  REM: his design 2026-11-06 (032.2): "Nagging (off/on). When it's on, a Nagging time picker appears below it, a shorter
//  REM: interval ... Nagging time: 1, 2, 5, 10, 15 (starts at 15)." His word (032.3, "if AlarmKit sounds like it can handle
//  REM: both as much as we need"): use Apple's AlarmKit — a real alarm that sounds on silent and through Focus, with no
//  REM: special approval from Apple, so no Critical Alerts. AlarmKit has its own permission, so Settings gets Access Alarms.
//  REM: Apple's docs (read 2026-11-07, "Scheduling an alarm with AlarmKit"): iOS and iPadOS 26+ only — not the Mac, not
//  REM: Vision Pro — so Nagging exists on iPhone and iPad only. Needs NSAlarmKitUsageDescription in Info.plist (added).
//  REM: alarms are one-time, for TODAY only (at most 6), rebuilt whenever the app comes to the front; the daily reminder
//  REM: notification still comes every day, and opening it rebuilds that day's alarms.
//

#if os(iOS)
import AlarmKit
import SwiftUI

/// Milestones' alarms carry no extra data.
@available(iOS 26.1, *)
struct MilestonesAlarmData: AlarmMetadata {}

@available(iOS 26.1, *)
@MainActor
enum NaggingService {
    static let choices = [1, 2, 5, 10, 15]
    private static let idsKey = "naggingAlarmIDs"
    private static let maxToday = 6

    private static var stored: [String] {
        get { UserDefaults.standard.stringArray(forKey: idsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: idsKey) }
    }

    /// Asks Apple's Alarms question if needed. True when Milestones may set alarms.
    static func requestPermission() async -> Bool {
        (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    }

    /// Removes every Nagging alarm Milestones set.
    static func cancelAll() {
        for id in stored.compactMap(UUID.init(uuidString:)) { try? AlarmManager.shared.cancel(id: id) }
        stored = []
    }

    /// Today's alarms: every `minutes` after the reminder time, from now on, at most six.
    static func scheduleToday(hour: Int, minute: Int, minutes: Int) async {
        cancelAll()
        let calendar = Calendar.current
        guard let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: .now) else { return }
        var ids: [String] = []
        for n in 1...maxToday {
            let at = start.addingTimeInterval(TimeInterval(n * minutes * 60))
            guard at > Date.now, calendar.isDateInToday(at) else { continue }
            let parts = calendar.dateComponents([.hour, .minute], from: at)
            let schedule = Alarm.Schedule.relative(.init(
                time: .init(hour: parts.hour ?? 0, minute: parts.minute ?? 0), repeats: .never))
            let alert = AlarmPresentation.Alert(title: "Time to write today\u{2019}s entry")
            let attributes = AlarmAttributes<MilestonesAlarmData>(presentation: AlarmPresentation(alert: alert),
                                                                  metadata: MilestonesAlarmData(), tintColor: .blue)
            let id = UUID()
            let configuration = AlarmManager.AlarmConfiguration<MilestonesAlarmData>(schedule: schedule, attributes: attributes)
            if (try? await AlarmManager.shared.schedule(id: id, configuration: configuration)) != nil { ids.append(id.uuidString) }
        }
        stored = ids
    }
}
#endif
