import Observation
import ServiceManagement

/// The app's login item. Registering can need approval in System Settings, so always show the real status.
@Observable final class LaunchAtLoginViewModel {
    private(set) var isEnabled = SMAppService.mainApp.status == .enabled

    func setEnabled(_ enabled: Bool) {
        if enabled { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        isEnabled = SMAppService.mainApp.status == .enabled
    }
}
