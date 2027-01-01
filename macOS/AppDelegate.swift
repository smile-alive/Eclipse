import SwiftUI

/// SwiftUI 还没有对应写法的部分：窗口出现和关闭时切换 Dock 图标与焦点，以及退出前的收尾。
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let windowID = "main"

    let library = Library()
    /// 由窗口里的视图交过来，窗口关闭后仍然有效。
    var openWindow: OpenWindowAction?
    /// 释放后就收不到通知了，所以一直留着。
    private var observers: [NotificationCenter.ObservationToken] = []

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
            NotificationCenter.default.addObserver(of: NSWindow.self, for: .willClose) { [weak self] message in
                if message.window.isMain(id: Self.windowID) { self?.windowWillClose() }
            },
        ]
        library.sealWhenQuit()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await library.finishBeforeTerminating()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func showWindow() {
        Task {
            if NSApp.activationPolicy() == .accessory { await becomeRegularApp() }
            openWindow?(id: Self.windowID)
            NSApp.activate()
            // 系统可能不批准激活请求，那样窗口只会排在本 App 的窗口里，仍被别的 App 盖住。
            mainWindow?.orderFrontRegardless()
        }
    }

    func closeWindow() { mainWindow?.performClose(nil) }

    private var mainWindow: NSWindow? { NSApp.windows.first { $0.isMain(id: Self.windowID) } }

    private func windowWillClose() {
        library.lock()
        // 没有窗口后系统不会自动换 App，主动把焦点还给前一个。
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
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
    fileprivate func isMain(id: String) -> Bool { identifier?.rawValue.hasPrefix(id) == true }
}
