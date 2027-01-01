import Foundation

@testable import EclipseCore

/// 内存里的 Dock、登记表和访达侧边栏。每个测试各用一份，且只在测试自己的线程上访问。
final class FakeDesktop: @unchecked Sendable {
    var tiles: [[String: Any]] = []
    var documentTiles: [[String: Any]] = []
    var isReadable = true
    var isRegistrationBroken = false
    private(set) var writes = 0
    /// "+" 表示登记，"-" 表示注销。
    private(set) var registered: [String] = []
    private(set) var unregistered: [URL] = []
    private(set) var forgotten: [String] = []
    var sidebar: [String] = []

    var labels: [String?] { tiles.map(label) }
    var documentLabels: [String?] { documentTiles.map(label) }

    var desktop: Desktop {
        Desktop(
            dockTiles: { self.isReadable ? $0 == .apps ? self.tiles : self.documentTiles : nil },
            setDockTiles: { tiles, section in
                if section == .apps { self.tiles = tiles } else { self.documentTiles = tiles }
                self.writes += 1
            },
            register: {
                if self.isRegistrationBroken { throw CocoaError(.executableNotLoadable) }
                self.registered.append("+" + $0.lastPathComponent)
            },
            unregister: {
                self.registered += $0.map { "-" + $0.lastPathComponent }
                self.unregistered += $0
            },
            forgetRecents: { self.forgotten += $0.map(\.lastPathComponent) },
            sidebarIndex: { self.sidebar.firstIndex(of: $0.fileSystemPath) },
            removeFromSidebar: { urls in self.sidebar.removeAll { urls.map(\.fileSystemPath).contains($0) } },
            addToSidebar: { self.sidebar.insert($0.fileSystemPath, at: min($1, self.sidebar.count)) })
    }

    private func label(_ tile: [String: Any]) -> String? {
        (tile["tile-data"] as? [String: Any])?["file-label"] as? String
    }
}
