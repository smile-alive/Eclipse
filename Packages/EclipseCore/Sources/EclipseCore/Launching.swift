import AppKit

extension Vault {
    public func open(_ item: HiddenItem) async throws {
        guard let current = try current(item) else { return }
        let url = try unseal(current)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        if current.isApp {
            _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        } else {
            _ = try await NSWorkspace.shared.open(url, configuration: configuration)
        }
    }
}

extension HiddenItem {
    /// 请 App 退出并等它退完。它可能不肯退出，例如有未保存的内容，最多等 15 秒。
    @MainActor
    public func quit() async {
        guard isApp else { return }
        let path = url.fileSystemPath
        let instances = NSWorkspace.shared.runningApplications.filter {
            $0.bundleURL.map { AppTranslocation.originalPath(of: $0.fileSystemPath) } == path
        }
        for instance in instances { instance.terminate() }
        let start = ContinuousClock.now
        var isInFront = false
        while RunningProcesses().isUsing(self), ContinuousClock.now < start + .seconds(15) {
            try? await Task.sleep(for: .milliseconds(300))
            // 还没退出，多半是在问要不要保存。把它带到前面，用户才看得到。
            if !isInFront, ContinuousClock.now > start + .seconds(2), let instance = instances.first {
                NSApp.yieldActivation(to: instance)
                instance.activate(from: .current)
                isInFront = true
            }
        }
    }
}
