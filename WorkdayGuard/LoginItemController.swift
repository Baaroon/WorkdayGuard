import Combine
import Foundation
import ServiceManagement

@MainActor
final class LoginItemController: ObservableObject {
    private static let didAttemptAutomaticRegistration = "didAttemptAutomaticLoginRegistration"

    @Published private(set) var isEnabled = false
    @Published private(set) var errorMessage: String?

    init() {
        registerAutomaticallyIfNeeded()
        refresh()
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    private func refresh() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    private func registerAutomaticallyIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.didAttemptAutomaticRegistration) else { return }
        defaults.set(true, forKey: Self.didAttemptAutomaticRegistration)

        do {
            try SMAppService.mainApp.register()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
