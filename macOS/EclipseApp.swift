import SwiftUI

@main
struct EclipseApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window(Text(verbatim: "Eclipse"), id: AppDelegate.windowID) {
            RootView(library: delegate.library)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 640, height: 440)
        // 登录时启动不该出现窗口，要收到启动事件才知道是不是，所以由 `AppDelegate` 打开。
        .defaultLaunchBehavior(.suppressed)
        .commands {
            ItemCommands(library: delegate.library)
            // 习惯按 Cmd+Q 关窗口的人也要能留在菜单栏。退出只放在菜单栏图标里。
            CommandGroup(replacing: .appTermination) {
                Button("Close Window", action: delegate.closeWindow)
                    .keyboardShortcut("q")
            }
        }

        Settings { SettingsView(library: delegate.library) }

        MenuBarExtra {
            Button("Open Eclipse", action: delegate.showWindow)
            Button("Settings…", action: delegate.showSettings)
            Divider()
            Button("Quit Eclipse") { NSApp.terminate(nil) }
        } label: {
            StatusLabel(delegate: delegate)
        }
    }
}
