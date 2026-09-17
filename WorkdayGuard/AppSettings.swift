import Foundation

enum AppSettings {
    static let dailyGoalHours = "dailyGoalHours"
    static let warningMinutes = "warningMinutes"
    static let idleThresholdMinutes = "idleThresholdMinutes"
    static let lastICloudSyncDay = "lastICloudSyncDay"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            dailyGoalHours: 8.0,
            warningMinutes: 30.0,
            idleThresholdMinutes: 5.0
        ])
    }
}
