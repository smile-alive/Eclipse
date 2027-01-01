public import Foundation

/// 隐藏和恢复 App、文件和文件夹。
///
/// 本体只会在同一个卷内改名，不复制、不删除、不覆盖，也从不接触 App 的数据目录，所以任何一步失败都不会丢数据。
public struct Vault: Sendable {
    private let store: URL
    private let launchdDirectories: [URL]
    private let desktop: Desktop

    public init() {
        self.init(
            // 点开头让 Finder 不显示，.noindex 让 Spotlight 不索引。
            store: .libraryDirectory.appending(path: ".eclipse.noindex", directoryHint: .isDirectory),
            launchdDirectories: [
                URL(filePath: "/Library/LaunchDaemons"), URL(filePath: "/Library/LaunchAgents"),
                .libraryDirectory.appending(path: "LaunchAgents"),
            ],
            desktop: .live)
    }

    /// `store` 必须在资源库文件夹里，它的上一层会被当成资源库。
    init(store: URL, launchdDirectories: [URL], desktop: Desktop) {
        self.store = store
        self.launchdDirectories = launchdDirectories
        self.desktop = desktop
    }

    /// 所有已隐藏的项目，按隐藏的先后排序。记录损坏的不在其中，见 `unreadable()`。
    public func hidden() throws -> [HiddenItem] {
        try folders().compactMap { try? HiddenItem(folder: $0) }
    }

    /// 记录损坏的项目所在的文件夹。本体还在里面，但不知道原来的位置。
    public func unreadable() throws -> [URL] {
        try folders().filter { folder in
            do {
                _ = try HiddenItem(folder: folder)
                return false
            } catch {
                return true
            }
        }
    }

    private func folders() throws -> [URL] {
        guard FileManager.default.fileExists(atPath: store.fileSystemPath) else { return [] }
        return try FileManager.default.contentsOfDirectory(at: store, includingPropertiesForKeys: [.creationDateKey])
            .filter(\.hasDirectoryPath)
            .map { ($0, (try? $0.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast) }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    /// 检查时要对照的系统状态。一次检查多项时只读一次。
    public struct Surroundings: Sendable {
        let launchdStrings: [String]
        let processes: RunningProcesses
    }

    public func surroundings() throws -> Surroundings {
        Surroundings(
            launchdStrings: try Obstacle.launchdStrings(in: launchdDirectories), processes: RunningProcesses())
    }

    /// 检查 `url` 能不能隐藏，不能时抛出原因。不改动任何东西，也不读取文件夹内容，所以拖动途中不会弹出权限询问。
    @discardableResult
    public func check(_ url: URL, in surroundings: Surroundings? = nil) throws -> VisibleItem {
        guard let item = VisibleItem(url: url) else { throw VaultError.unsupported }
        let surroundings = try surroundings ?? self.surroundings()
        let library = store.deletingLastPathComponent()
        if let obstacle = try Obstacle.find(
            for: item, launchdStrings: surroundings.launchdStrings, library: library)
        {
            throw VaultError.blocked(obstacle)
        }
        guard !surroundings.processes.contains(inside: item.url) else { throw item.category.busyError }
        return item
    }

    public func hide(_ url: URL) throws {
        let item = try check(url)
        if item.kind == .folder, try Obstacle.containsApp(item.url) { throw VaultError.blocked(.containsApp) }

        let folder = store.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        do {
            // 记录先于移动落盘，中途崩溃也知道原来在哪。
            try writeRecord(record(of: item), in: folder)
            if item.category == .app {
                try AppIcon.png(of: item.url).write(to: HiddenItem.iconFile(in: folder), options: .atomic)
            }
            try conceal(item.url, as: item.category, bundleIdentifier: item.bundleIdentifier, in: folder)
        } catch {
            discard(folder)
            throw error
        }
    }

    /// 重新读取 `item`，已经不在时返回 nil。排队期间它可能打开过、重新藏好过或者移出了，位置会变。
    func current(_ item: HiddenItem) throws -> HiddenItem? {
        try hidden().first { $0.id == item.id }
    }

    /// 一起移出时的先后。后藏的先移出，相邻的图标在 Dock 和侧边栏里才会各回原位，上层文件夹也会先于里面的文件放回。
    public static func restorationOrder(_ items: [HiddenItem]) -> [HiddenItem] { items.reversed() }

    /// 移出，放回原来的位置。已经不在时什么都不做。
    public func restore(_ item: HiddenItem) throws {
        guard let item = try current(item) else { return }
        let category = item.category
        guard !RunningProcesses().isUsing(item) else { throw category.busyError }
        let destination = item.destination
        if item.form == .sealedApp { try OuterFolder.finishInterruptedRenewal(in: item.folder) }
        try Rename.move(
            item.url, toPath: item.hasOriginalName ? item.record.originalPath : destination.fileSystemPath,
            permission: category.permission)
        try updateDesktop(
            { if item.form == .openedApp { try unregister(item.url, movedTo: destination) } },
            {
                // 打开期间用户可能把它固定到了 Dock，那个图标指向隐藏位置。
                guard item.form != .sealedApp else { return }
                try desktop.unpin(item.url, bundleIdentifier: item.record.bundleIdentifier, in: category.dockSection)
            },
            { if category == .app { try desktop.register(destination) } },
            {
                guard item.hasOriginalName, let index = item.record.dockIndex, let tile = item.record.dockTile
                else { return }
                try desktop.pin(tile, at: index, in: category.dockSection, replacing: destination)
            },
            {
                guard item.hasOriginalName, let index = item.record.sidebarIndex else { return }
                // 隐藏中途中断时原来的那一项还在。
                desktop.removeFromSidebar([destination])
                desktop.addToSidebar(destination, index)
            },
            { discard(item.folder) })
    }

    /// 准备好打开，返回要打开的位置。本体始终留在隐藏位置，打开期间也搜不到。
    func unseal(_ item: HiddenItem) throws -> URL {
        guard item.form == .sealedApp else { return item.url }
        try OuterFolder.finishInterruptedRenewal(in: item.folder)
        let opened = HiddenItem.openedFolder(in: item.folder)
        try FileManager.default.createDirectory(at: opened, withIntermediateDirectories: true)
        let bundle = opened.appending(path: item.destination.lastPathComponent, directoryHint: .isDirectory)
        try Rename.move(item.url, to: bundle, permission: .appManagement)
        return bundle
    }

    /// 把打开过的文件从「最近使用的项目」里去掉。是打开它的 App 记上去的，Eclipse 没法阻止，只能事后清。
    public func forgetRecents(_ items: [HiddenItem]) {
        desktop.forgetRecents(items.filter { $0.form == .document }.map(\.url))
    }

    public func opened() throws -> [HiddenItem] {
        try hidden().filter { $0.form == .openedApp }
    }

    /// 重新藏好所有已经退出的 App，藏不好的留到下次。
    public func sealIdleApps() throws {
        for app in try opened() { try? sealIfIdle(app) }
    }

    public func sealIfIdle(_ app: HiddenItem) throws {
        guard let current = try current(app), !RunningProcesses().isUsing(current) else { return }
        try seal(current)
    }

    func seal(_ item: HiddenItem) throws {
        guard item.form == .openedApp else { return }
        guard !RunningProcesses().isUsing(item) else { throw item.category.busyError }
        try conceal(item.url, as: item.category, bundleIdentifier: item.record.bundleIdentifier, in: item.folder)
    }

    private func record(of item: VisibleItem) throws -> HiddenItem.Record {
        let pinned = try desktop.pinnedTile(
            for: item.url, bundleIdentifier: item.bundleIdentifier, in: item.category.dockSection)
        return HiddenItem.Record(
            originalPath: item.storedPath, bundleIdentifier: item.bundleIdentifier, dockIndex: pinned?.index,
            dockTile: pinned?.tile, sidebarIndex: desktop.sidebarIndex(item.url))
    }

    /// 写到磁盘上才返回。否则断电后可能本体已经移走，记录却是空的。
    private func writeRecord(_ record: HiddenItem.Record, in folder: URL) throws {
        let file = HiddenItem.recordFile(in: folder)
        try PropertyListEncoder().encode(record).write(to: file, options: .atomic)
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        guard fcntl(handle.fileDescriptor, F_FULLFSYNC) == 0 else { throw VaultError.lastSystemError }
    }

    /// 本体移好之后的步骤。一步失败不影响其余的，全部做完再报告。
    private func updateDesktop(_ steps: () throws -> Void...) throws {
        var hasFailed = false
        for step in steps {
            do { try step() } catch { hasFailed = true }
        }
        if hasFailed { throw VaultError.desktopNotUpdated }
    }

    private func conceal(_ url: URL, as category: Category, bundleIdentifier: String?, in folder: URL) throws {
        let hidden: URL
        switch category {
        case .app:
            try OuterFolder.checkRenewable(url)
            hidden = HiddenItem.sealedBundle(in: folder)
        case .document:
            let documents = HiddenItem.documentFolder(in: folder)
            try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
            hidden = documents.appending(path: url.lastPathComponent)
        }
        // 移走后「最近使用」里的记录会跟着指向新位置，按原路径就找不到了，所以先清。
        desktop.forgetRecents([url])
        try Rename.move(url, to: hidden, permission: category.permission)
        desktop.removeFromSidebar([url, hidden])
        if category == .app { try OuterFolder.renew(in: folder) }
        try updateDesktop(
            { if category == .app { try unregister(url, movedTo: hidden) } },
            { try desktop.unpin(url, bundleIdentifier: bundleIdentifier, in: category.dockSection) })
    }

    /// App 里面的小程序有自己的登记，路径里带着 App 的名字，要一起注销。
    private func unregister(_ app: URL, movedTo bundle: URL) throws {
        let contents = FileManager.default.enumerator(atPath: bundle.fileSystemPath)?.compactMap { $0 as? String } ?? []
        try desktop.unregister([app] + contents.filter { $0.hasSuffix(".app") }.map { app.appending(path: $0) })
    }

    /// 只删 Eclipse 自己写的文件，以及用访达看过后留下的 .DS_Store。
    private func discard(_ folder: URL) {
        remove(HiddenItem.documentFolder(in: folder), containingOnly: [])
        remove(HiddenItem.openedFolder(in: folder), containingOnly: [])
        remove(
            folder,
            containingOnly: [HiddenItem.recordFile(in: folder), HiddenItem.iconFile(in: folder)]
                .map(\.lastPathComponent))
    }

    /// 文件夹里还有别的东西时整个保留，那可能是没移完的本体。
    private func remove(_ folder: URL, containingOnly names: [String]) {
        let disposable = names + [".DS_Store"]
        guard let contents = try? FileManager.default.contentsOfDirectory(atPath: folder.fileSystemPath),
            Set(contents).isSubset(of: disposable)
        else { return }
        for name in contents { unlink(folder.appending(path: name).fileSystemPath) }
        rmdir(folder.fileSystemPath)
    }
}
