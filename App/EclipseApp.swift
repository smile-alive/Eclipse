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
        .commands { ItemCommands(library: delegate.library) }

        MenuBarExtra {
            Button("Open Eclipse", action: delegate.showWindow)
            Divider()
            Button("Quit Eclipse") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(nsImage: .statusIcon)
        }
    }
}
