import Foundation

/// 仓库会改动的系统状态：Dock 的固定图标、App 登记表、「最近使用的项目」和访达侧边栏。测试用假的实现替换它。
public struct Desktop: Sendable {
    /// Dock 分隔线两侧各存一份列表。
    enum DockSection: String {
        case apps = "persistent-apps"
        case documents = "persistent-others"
    }

    var dockTiles: @Sendable (DockSection) -> [[String: Any]]?
    var setDockTiles: @Sendable ([[String: Any]], DockSection) throws -> Void
    var register: @Sendable (URL) throws -> Void
    var unregister: @Sendable ([URL]) throws -> Void
    var forgetRecents: @Sendable ([URL]) -> Void
    /// 在访达侧边栏「个人收藏」里的位置，没有收藏时为 nil。
    var sidebarIndex: @Sendable (URL) -> Int?
    var removeFromSidebar: @Sendable ([URL]) -> Void
    var addToSidebar: @Sendable (URL, Int) -> Void

    public static let live = Desktop(
        dockTiles: { section in
            CFPreferencesAppSynchronize(dockDomain)
            return CFPreferencesCopyAppValue(section.rawValue as CFString, dockDomain) as? [[String: Any]]
        },
        setDockTiles: { tiles, section in
            CFPreferencesSetAppValue(section.rawValue as CFString, tiles as CFArray, dockDomain)
            guard CFPreferencesAppSynchronize(dockDomain) else { throw CocoaError(.fileWriteUnknown) }
            // Dock 只在启动时读取固定图标。正常退出时它可能把手上的旧列表写回来，所以强制结束，系统会立刻重启它。
            // 不看退出码，Dock 可能正好没在运行。
            try run("/usr/bin/killall", ["-KILL", "Dock"])
        },
        register: {
            guard try run(lsregister, ["-f", $0.fileSystemPath]) == 0 else { throw CocoaError(.executableLoad) }
        },
        // 不看退出码，路径已经移走或没有登记过时它也会报错。
        unregister: { try run(lsregister, ["-u"] + $0.map(\.fileSystemPath)) },
        forgetRecents: { sharedFileLists.removeFromRecents($0) },
        sidebarIndex: { sharedFileLists.sidebarIndex(of: $0) },
        removeFromSidebar: { sharedFileLists.removeFromSidebar($0) },
        addToSidebar: { sharedFileLists.addToSidebar($0, at: $1) }
    )

    private static var sharedFileLists: SharedFileLists { SharedFileLists(api: .system) }
    private static var dockDomain: CFString { "com.apple.dock" as CFString }
    // 注销登记没有公开 API，只能调用系统自带的工具。
    private static let lsregister =
        "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

    @discardableResult
    private static func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    /// `url` 在 Dock 中的位置和图标内容，没有固定时为 nil。
    func pinnedTile(
        for url: URL, bundleIdentifier: String?, in section: DockSection
    ) throws -> (index: Int, tile: Data)? {
        guard let tiles = dockTiles(section),
            let index = tiles.firstIndex(where: { Self.tile($0, matches: url, bundleIdentifier) })
        else { return nil }
        return (index, try PropertyListSerialization.data(fromPropertyList: tiles[index], format: .binary, options: 0))
    }

    func unpin(_ url: URL, bundleIdentifier: String?, in section: DockSection) throws {
        guard let tiles = dockTiles(section) else { return }
        let kept = tiles.filter { !Self.tile($0, matches: url, bundleIdentifier) }
        if kept.count < tiles.count { try setDockTiles(kept, section) }
    }

    /// 插入前去掉已经指向 `url` 的图标，隐藏中途中断时它会留下来。只比路径，同一个标识符的别的副本不动。
    func pin(_ tile: Data, at index: Int, in section: DockSection, replacing url: URL) throws {
        // 读不到现有图标时不能写入，否则会清空用户的 Dock。
        guard var tiles = dockTiles(section),
            let tile = try PropertyListSerialization.propertyList(from: tile, format: nil) as? [String: Any]
        else { return }
        tiles.removeAll { Self.tile($0, matches: url, nil) }
        tiles.insert(tile, at: min(index, tiles.count))
        try setDockTiles(tiles, section)
    }

    private static func tile(_ tile: [String: Any], matches url: URL, _ bundleIdentifier: String?) -> Bool {
        guard let data = tile["tile-data"] as? [String: Any] else { return false }
        if let bundleIdentifier, data["bundle-identifier"] as? String == bundleIdentifier { return true }
        guard let string = (data["file-data"] as? [String: Any])?["_CFURLString"] as? String else { return false }
        return URL(string: string)?.fileSystemPath == url.fileSystemPath
    }
}
