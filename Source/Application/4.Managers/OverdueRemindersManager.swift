//
//  OverdueRemindersManager.swift
//  HitHappens
//

import Foundation
import UserNotifications
//
import Common
import Domain

struct OverdueReminder: Equatable {
    static let idPrefix = "overdue."

    let id: String
    let title: String
    let body: String
    let date: Date

    /// nil when there is nothing to schedule: not enough events, archived, or the moment has already passed
    init?(tracker: Model.TrackedEntity, now: Date = Date(), calendar: Calendar = .current) {
        let insights = Model.TrackerInsights(dates: (tracker.cascadeEvents ?? []).map(\.recordDate), now: now, calendar: calendar)
        guard !tracker.archived, let usual = insights.usualIntervalDays, let overdueAfter = insights.overdueAfterDays,
              let date = insights.overdueReminderDate(calendar: calendar), date > now else {
            return nil
        }
        self.id = Self.idPrefix + tracker.id
        self.title = tracker.name
        self.body = "Usual: %@. It has been %@.".localizedFormat(
            InsightsText.every(days: usual).lowercased(), InsightsText.duration(days: overdueAfter)
        )
        self.date = date
    }
}

protocol NotificationSchedulerProtocol {
    func requestPermission() async -> Bool
    func pendingIds() async -> [String]
    func add(_ reminder: OverdueReminder) async
    func remove(ids: [String])
}

struct NotificationScheduler: NotificationSchedulerProtocol {
    private var center: UNUserNotificationCenter { .current() }

    func requestPermission() async -> Bool {
        await (try? center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func pendingIds() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func add(_ reminder: OverdueReminder) async {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(.init(identifier: reminder.id, content: content, trigger: trigger))
    }

    func remove(ids: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}

/// "You usually do this by now" reminders. The user turns them on for each tracker, and on this device only.
@MainActor
final class OverdueRemindersManager {
    static let shared = OverdueRemindersManager(
        preferences: DependenciesManager.Repository.nonSecureAppPreferences,
        scheduler: NotificationScheduler()
    )

    private var preferences: NonSecureAppPreferencesProtocol
    private let scheduler: NotificationSchedulerProtocol

    init(preferences: NonSecureAppPreferencesProtocol, scheduler: NotificationSchedulerProtocol) {
        self.preferences = preferences
        self.scheduler = scheduler
    }

    func isEnabled(trackerId: String) -> Bool {
        preferences.overdueReminderTrackerIds.contains(trackerId)
    }

    /// Returns false if the user does not allow notifications
    func enable(tracker: Model.TrackedEntity) async -> Bool {
        guard await scheduler.requestPermission() else { return false }
        if !isEnabled(trackerId: tracker.id) {
            preferences.overdueReminderTrackerIds.append(tracker.id)
        }
        if let reminder = OverdueReminder(tracker: tracker) {
            await scheduler.add(reminder)
        }
        return true
    }

    func disable(trackerId: String) {
        preferences.overdueReminderTrackerIds.removeAll { $0 == trackerId }
        scheduler.remove(ids: [OverdueReminder.idPrefix + trackerId])
    }

    /// Call when the trackers change: each new event moves the reminder forward
    func refresh(trackers: [Model.TrackedEntity]) async {
        let enabled = Set(preferences.overdueReminderTrackerIds)
        let reminders = trackers.filter { enabled.contains($0.id) }.compactMap { OverdueReminder(tracker: $0) }
        let valid = Set(reminders.map(\.id))
        let obsolete = await scheduler.pendingIds().filter { $0.hasPrefix(OverdueReminder.idPrefix) && !valid.contains($0) }
        if !obsolete.isEmpty {
            scheduler.remove(ids: obsolete)
        }
        for reminder in reminders {
            await scheduler.add(reminder)
        }
    }
}
