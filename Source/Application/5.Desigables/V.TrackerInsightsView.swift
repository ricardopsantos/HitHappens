//
//  V.TrackerInsightsView.swift
//  HitHappens
//

import SwiftUI
//
import Common
import DesignSystem
import Domain

struct TrackerInsightsView: View {
    let tracker: Model.TrackedEntity
    @State private var reminderIsOn = false
    @State private var notificationsDenied = false

    private var insights: Model.TrackerInsights {
        .init(dates: (tracker.cascadeEvents ?? []).map(\.recordDate))
    }

    var body: some View {
        let insights = insights
        VStack(spacing: SizeNames.defaultMarginSmall) {
            Text("Insights".localizedMissing)
                .fontSemantic(.headlineBold)
                .textColor(ColorSemantic.labelPrimary.color)
            if let last = insights.lastText {
                row("Last time".localizedMissing, last)
            }
            if let usual = insights.usualText {
                row("Usual".localizedMissing, usual)
            }
            row("This month".localizedMissing, insights.thisMonthText)
            if insights.isOverdue {
                Label("It is taking longer than usual".localizedMissing, systemImage: "exclamationmark.circle")
                    .fontSemantic(.bodyBold)
                    .foregroundStyle(ColorSemantic.danger.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if insights.usualIntervalDays == nil {
                Text(
                    "After events on %d different days, you will see here how often it usually happens."
                        .localizedFormat(Model.TrackerInsights.minimumDaysForUsualInterval)
                )
                .fontSemantic(.footnote)
                .textColor(ColorSemantic.labelSecondary.color)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if !tracker.archived {
                Toggle(isOn: Binding(get: { reminderIsOn }, set: { setReminder($0) })) {
                    Text("Remind me when it takes longer than usual".localizedMissing)
                        .fontSemantic(.body)
                        .textColor(ColorSemantic.labelPrimary.color)
                }
                .tint(ColorSemantic.primary.color)
                .accessibilityIdentifier(Accessibility.toggleReminder.identifier)
            }
        }
        .onAppear {
            reminderIsOn = OverdueRemindersManager.shared.isEnabled(trackerId: tracker.id)
        }
        .alert("Notifications are off".localizedMissing, isPresented: $notificationsDenied) {
            Button("Settings".localizedMissing) {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel".localizedMissing, role: .cancel) {}
        } message: {
            Text("Allow notifications in Settings to receive reminders.".localizedMissing)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        TitleAndValueView(title: title, value: value, style: .horizontal)
    }

    private func setReminder(_ isOn: Bool) {
        reminderIsOn = isOn
        guard isOn else {
            OverdueRemindersManager.shared.disable(trackerId: tracker.id)
            return
        }
        Task {
            let allowed = await OverdueRemindersManager.shared.enable(tracker: tracker)
            if !allowed {
                reminderIsOn = false
                notificationsDenied = true
            }
        }
    }
}
