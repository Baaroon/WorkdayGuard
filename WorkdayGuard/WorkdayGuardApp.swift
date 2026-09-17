import AppKit
import SwiftUI

@main
struct WorkdayGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var tracker = ActivityTracker.shared
    @StateObject private var loginItemController = LoginItemController()

    var body: some Scene {
        MenuBarExtra {
            Text("Today: \(tracker.formattedTodayTotal)")
            Text(tracker.isCounting ? "Tracking active time" : "Paused")
                .foregroundStyle(.secondary)
            if tracker.todayMeetingDuration > 0 {
                Text(
                    "Meetings reserved: \(WorkDurationFormatter.hoursAndMinutes(tracker.todayMeetingDuration))"
                )
            }
            Divider()
            SettingsLink {
                Label("Settings…", systemImage: "gearshape")
            }
            Button("Quit WorkdayGuard") {
                NSApplication.shared.terminate(nil)
            }
        } label: {
            Text("👩🏻‍💻 \(tracker.formattedTodayTotal)")
                .monospacedDigit()
        }

        Settings {
            SettingsView(
                loginItemController: loginItemController,
                tracker: tracker
            )
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var isDuplicateInstance = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        guard
            let bundleIdentifier = Bundle.main.bundleIdentifier,
            let existingInstance = NSRunningApplication
                .runningApplications(withBundleIdentifier: bundleIdentifier)
                .first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })
        else {
            return
        }

        isDuplicateInstance = true
        existingInstance.activate()
        NSApplication.shared.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isDuplicateInstance else { return }
        ActivityTracker.shared.stop()
    }
}
