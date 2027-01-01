import SwiftUI

@main
struct EclipseApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window(Text(verbatim: "Eclipse"), id: AppDelegate.windowID) {
            RootView(delegate: delegate)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 640, height: 440)
        // 上次退出时窗口关着，启动时也要打开。
        .defaultLaunchBehavior(.presented)
        .commands {
            ItemCommands(library: delegate.library)
            // 习惯按 Cmd+Q 关窗口的人也要能留在菜单栏。退出只放在菜单栏图标里。
            CommandGroup(replacing: .appTermination) {
                Button("Close Window", action: delegate.closeWindow)
                    .keyboardShortcut("q")
            }
        }

        MenuBarExtra {
            Button("Open Eclipse", action: delegate.showWindow)
            Divider()
            Button("Quit Eclipse") { NSApp.terminate(nil) }
        } label: {
            Image(nsImage: .statusIcon)
        }
    }
}
