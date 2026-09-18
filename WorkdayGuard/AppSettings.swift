import Foundation

enum AppSettings {
    static let dailyGoalHours = "dailyGoalHours"
    static let warningMinutes = "warningMinutes"
    static let idleThresholdMinutes = "idleThresholdMinutes"
    static let lastICloudSyncDay = "lastICloudSyncDay"

    static func reminderWarningSentKey(for day: String) -> String {
        "reminderWarningSent-\(day)"
    }

    static func reminderGoalSentKey(for day: String) -> String {
        "reminderGoalSent-\(day)"
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            dailyGoalHours: 8.0,
            warningMinutes: 30.0,
            idleThresholdMinutes: 5.0
        ])
    }
}
