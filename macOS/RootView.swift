import EclipseCore
import SwiftUI

struct RootView: View {
    let delegate: AppDelegate
    @Bindable private var library: Library

    /// 第一次排版时还量不到，先用没有工具栏时的高度。
    @State private var titleBarHeight: CGFloat = 32
    @Environment(\.appearsActive) private var isWindowActive
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    init(delegate: AppDelegate) {
        self.delegate = delegate
        library = delegate.library
    }

    var body: some View {
        ZStack {
            if library.isUnlocked {
                LibraryView(library: library)
                    .transition(ZoomTransition(start: 0.97, end: 0.97, reduceMotion: reduceMotion))
            } else {
                LockedView(library: library)
                    .transition(ZoomTransition(start: 1.03, end: 1.03, reduceMotion: reduceMotion))
            }
        }
        // 系统会再加上标题栏的高度，解锁后有工具栏时更高，所以先减掉，窗口才不会忽高忽低。
        .frame(
            minWidth: 480, maxWidth: 1080, minHeight: 440 - titleBarHeight, maxHeight: 760 - titleBarHeight
        )
        .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.top) { titleBarHeight = $0 }
        .windowFullScreenBehavior(.disabled)
        .onAppear { delegate.openWindow = openWindow }
        .onChange(of: isWindowActive) {
            if isWindowActive { Task { await library.refresh() } }
        }
        .animation(.easeInOut(duration: 0.25), value: library.isUnlocked)
        .alert(library.failure?.title ?? "", item: $library.failure) { failure in
            if let settings = failure.permission?.settings {
                Button("Open System Settings") { openURL(settings) }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK") {}
            }
        } message: { failure in
            Text(failure.reason)
        }
    }
}

extension VaultError.Permission {
    fileprivate var settings: URL? {
        let pane =
            switch self {
            case .appManagement: "Privacy_AppBundles"
            case .filesAndFolders: "Privacy_FilesAndFolders"
            }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")
    }
}
