import SwiftUI

/// SwiftUI 还没有对应写法的部分：窗口出现和关闭时切换 Dock 图标与焦点，以及退出前的收尾。
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let windowID = "main"

    let library = Library()
    private var openWindow: OpenWindowAction?
    private var openSettings: OpenSettingsAction?
    /// 启动时可能比上面两个方法先要打开窗口，等它们交过来再补开。
    private var pendingShow: (() -> Void)?
    /// 释放后就收不到通知了，所以一直留着。
    private var observers: [NotificationCenter.ObservationToken] = []
    private var eventMonitor: Any?
    private var coveredWindows: [NSWindow] = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        // 只有一个窗口，用不上标签页。
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let workspace = NSWorkspace.shared
        observers = [
            workspace.notificationCenter.addObserver(of: workspace, for: .didLaunchApplication) { [weak self] _ in
                self?.refresh()
            },
            workspace.notificationCenter.addObserver(of: workspace, for: .didTerminateApplication) { [weak self] _ in
                self?.refresh()
            },
            workspace.notificationCenter.addObserver(of: workspace, for: .willSleep) { [weak self] _ in
                self?.willSleep()
            },
            workspace.notificationCenter.addObserver(of: workspace, for: .didWake) { [weak self] _ in
                self?.didWake()
            },
            NotificationCenter.default.addObserver(of: NSWindow.self, for: .willClose) { [weak self] message in
                self?.windowWillClose(message.window)
            },
            NotificationCenter.default.addObserver(of: NSWindow.self, for: .didBecomeMain) { [library] message in
                library.isInSettings = !message.window.isMain
            },
        ]
        let uses: NSEvent.EventTypeMask = [
            .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .scrollWheel, .magnify, .keyDown,
        ]
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: uses) { [library] event in
            library.noteUse()
            return event
        }
        library.sealWhenQuit()
        if isOpenedAtLogin {
            NSApp.setActivationPolicy(.accessory)
        } else {
            showWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // `becomeRegularApp` 也会发来这个事件，那时要打开的可能是设置窗口。
        let sender = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: keySenderPIDAttr)
        if sender?.int32Value != ProcessInfo.processInfo.processIdentifier { showWindow() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await library.finishBeforeTerminating()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func receive(_ openWindow: OpenWindowAction, _ openSettings: OpenSettingsAction) {
        self.openWindow = openWindow
        self.openSettings = openSettings
        pendingShow?()
        pendingShow = nil
    }

    func showWindow() {
        show(where: { $0.isMain }, opening: { $0.openWindow?(id: Self.windowID) })
    }

    func showSettings() {
        show(where: { $0.canBecomeMain && !$0.isMain }, opening: { $0.openSettings?() })
    }

    func closeWindow() { NSApp.mainWindow?.performClose(nil) }

    private func show(where isTarget: @escaping (NSWindow) -> Bool, opening open: @escaping (AppDelegate) -> Void) {
        guard openWindow != nil else {
            pendingShow = { [weak self] in self?.show(where: isTarget, opening: open) }
            return
        }
        Task {
            if NSApp.activationPolicy() == .accessory { await becomeRegularApp() }
            open(self)
            NSApp.activate()
            // 系统可能不批准激活请求，那样窗口只会排在本 App 的窗口里，仍被别的 App 盖住。
            NSApp.windows.first(where: isTarget)?.orderFrontRegardless()
        }
    }

    private func windowWillClose(_ window: NSWindow) {
        if window.isMain { library.lock() }
        guard window.canBecomeMain else { return }
        let isLast = !NSApp.windows.contains {
            $0 !== window && $0.canBecomeMain && ($0.isVisible || $0.isMiniaturized)
        }
        guard isLast else { return }
        // 没有窗口后系统不会自动换 App，主动把焦点还给前一个。
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    /// 唤醒时屏幕会先显示睡前的画面，来不及判断有没有超时，所以睡前就把窗口藏起来。
    private func willSleep() {
        guard library.isUnlocked else { return }
        coveredWindows += NSApp.windows.filter { $0.isVisible && $0.alphaValue == 1 }
        for window in coveredWindows { window.alphaValue = 0 }
    }

    private func didWake() {
        library.scheduleAutoLock()
        Task {
            // 切换到锁定页的动画有 0.25 秒，那期间还看得见列表。
            if !library.isUnlocked { try? await Task.sleep(for: .milliseconds(300)) }
            for window in coveredWindows { window.alphaValue = 1 }
            coveredWindows = []
        }
    }

    private var isOpenedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEOpenApplication else {
            return false
        }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    private func refresh() {
        Task { await library.refresh() }
    }

    /// 窗口打开期间作为普通 App 运行，会显示 Dock 图标。
    ///
    /// 系统验证框关闭时，焦点只会直接还给普通 App；菜单栏 App 会被跳过，前一个 App 会被激活并盖上来。
    /// 系统以取得焦点那一刻的身份为准，所以已有焦点时要先让出，换好身份再取回。
    private func becomeRegularApp() async {
        if NSApp.isActive {
            NSApp.hide(nil)
            for _ in 0..<20 where NSApp.isActive { try? await Task.sleep(for: .milliseconds(10)) }
        }
        NSApp.setActivationPolicy(.regular)
        // 系统可能不理会 NSApp.activate()，但允许「重新打开」自己。
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        _ = try? await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
    }
}

extension NSWindow {
    /// SwiftUI 用场景的 id 作为窗口标识的开头。
    fileprivate var isMain: Bool { identifier?.rawValue.hasPrefix(AppDelegate.windowID) == true }
}
