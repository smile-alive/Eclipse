import ServiceManagement

@Observable
final class LoginItem {
    private(set) var failure: String?
    private var isRegistered = SMAppService.mainApp.status == .enabled

    var isEnabled: Bool {
        get { isRegistered }
        set { setEnabled(newValue) }
    }

    func refresh() {
        isRegistered = SMAppService.mainApp.status == .enabled
    }

    private func setEnabled(_ isEnabled: Bool) {
        failure = nil
        do {
            if isEnabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            failure = error.localizedDescription
        }
        if isEnabled, SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        refresh()
    }
}
