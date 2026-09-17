import Foundation
import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettings.dailyGoalHours) private var dailyGoalHours = 8.0
    @AppStorage(AppSettings.warningMinutes) private var warningMinutes = 30.0
    @AppStorage(AppSettings.idleThresholdMinutes) private var idleThresholdMinutes = 5.0
    @ObservedObject var loginItemController: LoginItemController
    @ObservedObject var tracker: ActivityTracker

    var body: some View {
        Form {
            Section("Workday") {
                Stepper(value: $dailyGoalHours, in: 1...16, step: 0.25) {
                    LabeledContent(
                        "Daily goal",
                        value: WorkDurationFormatter.hoursAndMinutes(dailyGoalHours * 3_600)
                    )
                }
                Stepper(value: $warningMinutes, in: 5...120, step: 5) {
                    LabeledContent("Warn me before", value: "\(Int(warningMinutes)) minutes")
                }
                Stepper(value: $idleThresholdMinutes, in: 1...30, step: 1) {
                    LabeledContent("Pause after inactivity", value: "\(Int(idleThresholdMinutes)) minutes")
                }
            }

            Section("Today's Meetings") {
                Stepper(value: meetingHours, in: 0...16, step: 0.25) {
                    LabeledContent(
                        "Reserved meeting time",
                        value: WorkDurationFormatter.hoursAndMinutes(tracker.todayMeetingDuration)
                    )
                }
                LabeledContent(
                    "Regular work target",
                    value: WorkDurationFormatter.hoursAndMinutes(regularWorkTarget)
                )
            }

            Section("Startup") {
                Toggle(
                    "Launch WorkdayGuard at login",
                    isOn: Binding(
                        get: { loginItemController.isEnabled },
                        set: { loginItemController.setEnabled($0) }
                    )
                )
                if let errorMessage = loginItemController.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section("iCloud") {
                LabeledContent("History", value: tracker.iCloudStatus)
                Button("Sync Now") {
                    tracker.syncICloudHistory()
                }
            }

            Section("Last 7 Days") {
                ForEach(tracker.recentDays) { day in
                    LabeledContent(
                        day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                        value: WorkDurationFormatter.hoursAndMinutes(day.duration)
                    )
                }
            }

            if let persistenceError = tracker.persistenceError {
                Section("Storage") {
                    Text(persistenceError)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 620)
        .onChange(of: dailyGoalHours) { tracker.refreshSettings() }
        .onChange(of: warningMinutes) { tracker.refreshSettings() }
        .onChange(of: idleThresholdMinutes) { tracker.refreshSettings() }
    }

    private var meetingHours: Binding<Double> {
        Binding(
            get: { tracker.todayMeetingDuration / 3_600 },
            set: { tracker.setTodayMeetingDuration($0 * 3_600) }
        )
    }

    private var regularWorkTarget: TimeInterval {
        max(dailyGoalHours * 3_600 - tracker.todayMeetingDuration, 0)
    }
}
