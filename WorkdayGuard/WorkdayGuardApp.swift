import AppKit
import SwiftUI

@main
struct WorkdayGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var tracker = ActivityTracker.shared
    @StateObject private var loginItemController = LoginItemController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarMenu(
                loginItemController: loginItemController,
                tracker: tracker
            )
        } label: {
            Text("👩🏻‍💻 \(tracker.formattedTodayTotal)")
                .monospacedDigit()
        }

        Settings {
            SettingsView(
                loginItemController: loginItemController,
                tracker: tracker
            )
            .background(SettingsWindowAccessor())
        }
    }
}

private struct MenuBarMenu: View {
    @Environment(\.openSettings) private var openSettings
    @ObservedObject var loginItemController: LoginItemController
    @ObservedObject var tracker: ActivityTracker

    var body: some View {
        Text("Today: \(tracker.formattedTodayTotal)")
        Text(tracker.isCounting ? "Tracking active time" : "Paused")
            .foregroundStyle(.secondary)
        if tracker.todayMeetingDuration > 0 {
            Text(
                "Meetings reserved: \(WorkDurationFormatter.hoursAndMinutes(tracker.todayMeetingDuration))"
            )
        }
        Divider()
        Button {
            SettingsPresenter.open(openSettings: openSettings)
        } label: {
            Label("Settings…", systemImage: "gearshape")
        }
        Button("Quit WorkdayGuard") {
            NSApplication.shared.terminate(nil)
        }
    }
}

private enum SettingsPresenter {
    @MainActor
    static func open(openSettings: OpenSettingsAction) {
        NSApp.activate(ignoringOtherApps: true)
        openSettings()
        bringSettingsWindowToFront()
    }

    @MainActor
    static func bringSettingsWindowToFront() {
        guard let window = settingsWindow else { return }
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private static var settingsWindow: NSWindow? {
        NSApp.windows.first { window in
            window.identifier?.rawValue == "com.apple.SwiftUI.Settings"
                || window.title.localizedCaseInsensitiveContains("settings")
        }
    }
}

private struct SettingsWindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        Task { @MainActor in
            SettingsPresenter.bringSettingsWindowToFront()
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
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
