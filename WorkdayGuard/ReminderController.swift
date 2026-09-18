import Foundation
import UserNotifications

final class ReminderController: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private(set) var isAuthorized = false

    override init() {
        super.init()
        center.delegate = self
        refreshAuthorizationStatus()
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            self?.isAuthorized = granted
        }
    }

    func sendWarning(
        activeTime: TimeInterval,
        meetingTime: TimeInterval,
        goal: TimeInterval,
        completion: @escaping @Sendable (Bool) -> Void = { _ in }
    ) {
        send(
            title: "Your workday is nearly complete",
            body: Self.summary(
                activeTime: activeTime,
                meetingTime: meetingTime,
                goal: goal
            ),
            completion: completion
        )
    }

    func sendGoalReached(
        activeTime: TimeInterval,
        meetingTime: TimeInterval,
        goal: TimeInterval,
        completion: @escaping @Sendable (Bool) -> Void = { _ in }
    ) {
        send(
            title: meetingTime > 0 ? "Stop regular work" : "Workday complete",
            body: Self.summary(
                activeTime: activeTime,
                meetingTime: meetingTime,
                goal: goal
            ),
            completion: completion
        )
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    private func refreshAuthorizationStatus() {
        center.getNotificationSettings { [weak self] settings in
            self?.isAuthorized = settings.authorizationStatus == .authorized
        }
    }

    private func send(
        title: String,
        body: String,
        completion: @escaping @Sendable (Bool) -> Void
    ) {
        center.getNotificationSettings { [weak self] settings in
            guard let self else {
                completion(false)
                return
            }

            self.isAuthorized = settings.authorizationStatus == .authorized

            switch settings.authorizationStatus {
            case .notDetermined:
                self.requestAuthorization()
                completion(false)
            case .authorized:
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default
                let request = UNNotificationRequest(
                    identifier: UUID().uuidString,
                    content: content,
                    trigger: nil
                )
                self.center.add(request) { error in
                    completion(error == nil)
                }
            default:
                completion(false)
            }
        }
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
