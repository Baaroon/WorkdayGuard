import AppKit
import Combine
import CoreGraphics
import Foundation

@MainActor
final class ActivityTracker: ObservableObject {
    static let shared = ActivityTracker()

    @Published private(set) var todayTotal: TimeInterval = 0
    @Published private(set) var todayMeetingDuration: TimeInterval = 0
    @Published private(set) var recentDays: [DailyTotal] = []
    @Published private(set) var isCounting = false
    @Published private(set) var persistenceError: String?
    @Published private(set) var iCloudStatus = "Not synced today"

    private let reminderController = ReminderController()
    private let cloudHistorySync = CloudHistorySync()
    private var store: LedgerStore?
    private var meetingAllowanceStore: MeetingAllowanceStore?
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var sessionAvailable = true
    private var lastTick = Date()
    private var unsavedDuration: TimeInterval = 0
    private var isICloudSyncInProgress = false
    private var nextICloudSyncAttempt = Date.distantPast

    private init() {
        AppSettings.registerDefaults()

        do {
            let store = try LedgerStore()
            self.store = store
            todayTotal = store.ledger.total(on: Date())
            recentDays = store.ledger.recentDays(endingOn: Date(), count: 7)
        } catch {
            persistenceError = error.localizedDescription
        }

        do {
            let meetingAllowanceStore = try MeetingAllowanceStore()
            self.meetingAllowanceStore = meetingAllowanceStore
            todayMeetingDuration = meetingAllowanceStore.duration(on: Date())
        } catch {
            persistenceError = error.localizedDescription
        }

        reminderController.requestAuthorization()
        observeSystemState()
        let tickTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(tickTimer, forMode: .common)
        timer = tickTimer
#if WORKDAYGUARD_LOCAL
        iCloudStatus = "Disabled in local build"
#else
        syncICloudHistoryIfNeeded(at: Date())
#endif
        evaluateReminders(at: Date())
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        persist()
    }

    func refreshSettings() {
        lastTick = Date()
    }

    func setTodayMeetingDuration(_ duration: TimeInterval) {
        guard let meetingAllowanceStore else { return }

        do {
            try meetingAllowanceStore.setDuration(duration, on: Date())
            todayMeetingDuration = meetingAllowanceStore.duration(on: Date())
            persistenceError = nil
            evaluateReminders(at: Date())
        } catch {
            persistenceError = error.localizedDescription
        }
    }

    func syncICloudHistory() {
#if WORKDAYGUARD_LOCAL
        iCloudStatus = "Disabled in local build"
        return
#endif
        guard !isICloudSyncInProgress else { return }
        guard let store else {
            iCloudStatus = "Local history unavailable"
            return
        }

        isICloudSyncInProgress = true
        iCloudStatus = "Syncing…"
        let localTotals = store.ledger.totalsSnapshot
        let syncDay = CalendarDayKey.value(for: Date())
        Task { [weak self, cloudHistorySync, localTotals, syncDay] in
            do {
                let mergedTotals = try await cloudHistorySync.synchronize(
                    localTotals: localTotals
                )
                guard let self, let store = self.store else { return }
                store.merge(maximumTotals: mergedTotals)
                try store.save()
                self.todayTotal = store.ledger.total(on: Date())
                self.recentDays = store.ledger.recentDays(endingOn: Date(), count: 7)
                UserDefaults.standard.set(syncDay, forKey: AppSettings.lastICloudSyncDay)
                self.isICloudSyncInProgress = false
                self.nextICloudSyncAttempt = .distantPast
                self.iCloudStatus = "Synced today"
            } catch {
                self?.isICloudSyncInProgress = false
                self?.nextICloudSyncAttempt = Date().addingTimeInterval(15 * 60)
                self?.iCloudStatus = "Unavailable: \(error.localizedDescription)"
            }
        }
    }

    var formattedTodayTotal: String {
        WorkDurationFormatter.hoursAndMinutes(todayTotal)
    }

    private func tick() {
        let now = Date()
        let elapsed = min(max(now.timeIntervalSince(lastTick), 0), 2)
        lastTick = now
        syncICloudHistoryIfNeeded(at: now)

        guard let store else {
            isCounting = false
            return
        }

        refreshMeetingAllowance(at: now)
        let idleLimit = UserDefaults.standard.double(forKey: AppSettings.idleThresholdMinutes) * 60
        let shouldCount = sessionAvailable && idleDuration < idleLimit
        isCounting = shouldCount

        guard shouldCount, elapsed > 0 else {
            todayTotal = store.ledger.total(on: now)
            refreshHistoryIfNeeded(at: now)
            evaluateReminders(at: now)
            return
        }

        let previousTotal = store.ledger.total(on: now)
        store.add(DateInterval(start: now.addingTimeInterval(-elapsed), end: now))
        todayTotal = store.ledger.total(on: now)
        if Int(previousTotal / 60) != Int(todayTotal / 60) {
            recentDays = store.ledger.recentDays(endingOn: now, count: 7)
        } else {
            refreshHistoryIfNeeded(at: now)
        }
        unsavedDuration += elapsed

        if unsavedDuration >= 30 {
            persist()
        }

        evaluateReminders(at: now)
    }

    private var idleDuration: TimeInterval {
        guard let anyInput = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    private func evaluateReminders(at date: Date) {
        let defaults = UserDefaults.standard
        let dayKey = CalendarDayKey.value(for: date)
        let goal = defaults.double(forKey: AppSettings.dailyGoalHours) * 3_600
        let warning = max(goal - defaults.double(forKey: AppSettings.warningMinutes) * 60, 0)
        let committedTime = todayTotal + todayMeetingDuration
        let warningSentKey = AppSettings.reminderWarningSentKey(for: dayKey)
        let goalSentKey = AppSettings.reminderGoalSentKey(for: dayKey)

        if committedTime >= warning, !defaults.bool(forKey: warningSentKey) {
            reminderController.sendWarning(
                activeTime: todayTotal,
                meetingTime: todayMeetingDuration,
                goal: goal
            ) { [warningSentKey] delivered in
                guard delivered else { return }
                Task { @MainActor in
                    UserDefaults.standard.set(true, forKey: warningSentKey)
                }
            }
        }

        if committedTime >= goal, !defaults.bool(forKey: goalSentKey) {
            reminderController.sendGoalReached(
                activeTime: todayTotal,
                meetingTime: todayMeetingDuration,
                goal: goal
            ) { [goalSentKey] delivered in
                guard delivered else { return }
                Task { @MainActor in
                    UserDefaults.standard.set(true, forKey: goalSentKey)
                }
            }
        }
    }

    private func refreshMeetingAllowance(at date: Date) {
        guard let meetingAllowanceStore else { return }
        let duration = meetingAllowanceStore.duration(on: date)
        if duration != todayMeetingDuration {
            todayMeetingDuration = duration
        }
    }

    private func syncICloudHistoryIfNeeded(at date: Date) {
#if WORKDAYGUARD_LOCAL
        return
#endif
        let syncDay = CalendarDayKey.value(for: date)
        let lastSyncDay = UserDefaults.standard.string(forKey: AppSettings.lastICloudSyncDay)

        if lastSyncDay == syncDay {
            if !isICloudSyncInProgress, iCloudStatus != "Synced today" {
                iCloudStatus = "Synced today"
            }
            return
        }

        guard date >= nextICloudSyncAttempt else { return }
        syncICloudHistory()
    }

    private func refreshHistoryIfNeeded(at date: Date) {
        guard let store else { return }
        if recentDays.first.map({ !Calendar.current.isDate($0.date, inSameDayAs: date) }) ?? true {
            recentDays = store.ledger.recentDays(endingOn: date, count: 7)
        }
    }

    private func observeSystemState() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        observe(workspaceCenter, name: NSWorkspace.willSleepNotification) { tracker in
            tracker.suspendSession()
        }
        observe(workspaceCenter, name: NSWorkspace.sessionDidResignActiveNotification) { tracker in
            tracker.suspendSession()
        }
        observe(workspaceCenter, name: NSWorkspace.didWakeNotification) { tracker in
            tracker.resumeSession()
        }
        observe(workspaceCenter, name: NSWorkspace.sessionDidBecomeActiveNotification) { tracker in
            tracker.resumeSession()
        }
        observe(workspaceCenter, name: NSWorkspace.willPowerOffNotification) { tracker in
            tracker.suspendSession()
        }

        let distributedCenter = DistributedNotificationCenter.default()
        observe(distributedCenter, name: Notification.Name("com.apple.screenIsLocked")) { tracker in
            tracker.suspendSession()
        }
        observe(distributedCenter, name: Notification.Name("com.apple.screenIsUnlocked")) { tracker in
            tracker.resumeSession()
        }
    }

    private func observe(
        _ center: NotificationCenter,
        name: Notification.Name,
        action: @escaping @MainActor (ActivityTracker) -> Void
    ) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                action(self)
            }
        }
        observers.append(observer)
    }

    private func suspendSession() {
        sessionAvailable = false
        isCounting = false
        lastTick = Date()
        persist()
    }

    private func resumeSession() {
        sessionAvailable = true
        lastTick = Date()
    }

    private func persist() {
        guard let store else { return }
        do {
            try store.save()
            unsavedDuration = 0
            persistenceError = nil
        } catch {
            persistenceError = error.localizedDescription
        }
    }
}
