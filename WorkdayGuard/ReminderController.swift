import Foundation
import UserNotifications

final class ReminderController: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func sendWarning(
        activeTime: TimeInterval,
        meetingTime: TimeInterval,
        goal: TimeInterval
    ) {
        send(
            title: "Your workday is nearly complete",
            body: Self.summary(
                activeTime: activeTime,
                meetingTime: meetingTime,
                goal: goal
            )
        )
    }

    func sendGoalReached(
        activeTime: TimeInterval,
        meetingTime: TimeInterval,
        goal: TimeInterval
    ) {
        send(
            title: meetingTime > 0 ? "Stop regular work" : "Workday complete",
            body: Self.summary(
                activeTime: activeTime,
                meetingTime: meetingTime,
                goal: goal
            )
        )
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    private func send(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    private static func hours(_ interval: TimeInterval) -> String {
        String(format: "%.1f hours", interval / 3_600)
    }

    private static func summary(
        activeTime: TimeInterval,
        meetingTime: TimeInterval,
        goal: TimeInterval
    ) -> String {
        if meetingTime > 0 {
            return "\(hours(activeTime)) worked plus \(hours(meetingTime)) reserved for meetings toward your \(hours(goal)) day."
        }
        return "\(hours(activeTime)) worked today. Your goal is \(hours(goal))."
    }
}
