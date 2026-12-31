import SwiftUI

/// 右键或按住 Control 单击时，在菜单弹出之前调用。
///
/// SwiftUI 的 `contextMenu` 不会告知菜单要打开了，菜单内容的 `onAppear` 等到菜单关闭才触发，
/// 盖一层视图接事件又会让菜单弹不出来，所以只旁听事件，不拦截。
struct SecondaryPress: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context: Context) -> Listener { Listener() }

    func updateNSView(_ view: Listener, context: Context) {
        view.action = context.environment.isEnabled ? action : {}
    }

    final class Listener: NSView {
        var action: () -> Void = {}
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] in
                self?.handle($0)
                return $0
            }
        }

        private func handle(_ event: NSEvent) {
            guard event.type == .rightMouseDown || event.modifierFlags.contains(.control),
                let window, event.window === window,
                // 图标可能滚到了工具栏下面。
                window.contentLayoutRect.contains(event.locationInWindow),
                bounds.contains(convert(event.locationInWindow, from: nil))
            else { return }
            action()
        }
    }
}
