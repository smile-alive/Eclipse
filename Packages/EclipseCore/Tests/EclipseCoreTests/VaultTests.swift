import Foundation
import Testing
import UniformTypeIdentifiers

@testable import EclipseCore

/// 在临时目录里用假 App 测试，不碰真实的 /Applications、Dock 和登记表。
///
/// 逐个运行：读取 App 图标时系统会登记它，同时登记太多会占满线程，互相等待，再也不返回。
@Suite(.serialized)
final class VaultTests {
    let files = FileManager.default
    let root: URL
    let library: URL
    let applications: URL
    let launchd: URL
    let desktop = FakeDesktop()
    let vault: Vault

    init() throws {
        // proc_pidpath 返回真实路径，而临时目录在 /var -> /private/var 符号链接下。
        let temporary = try #require(realpath(files.temporaryDirectory.fileSystemPath, nil))
        defer { free(temporary) }
        root = URL(filePath: String(cString: temporary)).appending(path: UUID().uuidString, directoryHint: .isDirectory)
        library = root.appending(path: "Library", directoryHint: .isDirectory)
        applications = root.appending(path: "Applications", directoryHint: .isDirectory)
        launchd = root.appending(path: "LaunchAgents", directoryHint: .isDirectory)
        for directory in [library, applications, launchd] {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        vault = Vault(
            store: library.appending(path: "store", directoryHint: .isDirectory),
            launchdDirectories: [launchd], desktop: desktop.desktop)
    }

    /// 读取图标时系统会自动登记假 App，要在真的登记表里注销。
    deinit {
        let remaining = (files.enumerator(atPath: root.fileSystemPath)?.allObjects as? [String] ?? [])
            .filter { $0.hasSuffix(".app") }.map { root.appending(path: $0) }
        try? Desktop.live.unregister(desktop.unregistered + remaining)
        try? files.removeItem(at: root)
    }

    @Test func hideThenRestoreKeepsTheSameBundleAndDockPosition() throws {
        let app = try makeApp("Diary")
        desktop.tiles = [tile("Other"), tile("Diary"), tile("Third")]
        let contents = try inode(of: app.url.appending(path: "Contents"))
        let created = Date(timeIntervalSince1970: 1_000_000_000)
        try files.setAttributes(
            [.creationDate: created, .modificationDate: created], ofItemAtPath: app.url.fileSystemPath)
        let quarantine = "01c1;6950a1b2;Safari;"
        #expect(setxattr(app.url.fileSystemPath, "com.apple.quarantine", quarantine, quarantine.utf8.count, 0, 0) == 0)

        try vault.hide(app.url)

        #expect(!files.fileExists(atPath: app.url.fileSystemPath))
        #expect(desktop.labels == ["Other", "Third"])
        #expect(desktop.registered == ["-Diary.app"])
        let hidden = try #require(try vault.hidden().first)
        #expect(hidden.name == "Diary")
        #expect(hidden.form == .sealedApp)
        #expect(files.fileExists(atPath: hidden.appIcon.fileSystemPath))

        try vault.restore(hidden)

        #expect(try inode(of: app.url.appending(path: "Contents")) == contents)
        let attributes = try files.attributesOfItem(atPath: app.url.fileSystemPath)
        #expect(attributes[.creationDate] as? Date == created)
        #expect(attributes[.modificationDate] as? Date == created)
        #expect(getxattr(app.url.fileSystemPath, "com.apple.quarantine", nil, 0, 0, 0) == quarantine.utf8.count)
        #expect(try String(contentsOf: app.url.appending(path: "Contents/note.txt"), encoding: .utf8) == "Diary")
        #expect(desktop.labels == ["Other", "Diary", "Third"])
        #expect(desktop.registered == ["-Diary.app", "+Diary.app"])
        #expect(try vault.hidden().isEmpty)
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    /// 系统按类型、名字和文件编号三条线索找 App，藏好后三条都要断掉。重新藏好时也一样。
    @Test func sealedAppCannotBeRecognizedByTheSystem() throws {
        // 名字里带点，确认它不会被当成扩展名。
        let app = try makeApp("Diary 2.0")
        let original = try inode(of: app.url)
        try vault.hide(app.url)
        let first = try #require(try vault.hidden().first)
        try expectUnrecognizable(first, formerly: original)

        let opened = try vault.unseal(first)
        #expect(opened.lastPathComponent == "Diary 2.0.app")
        #expect(try opened.resourceValues(forKeys: [.isApplicationKey]).isApplication == true)
        let whileOpen = try inode(of: opened)
        try vault.seal(#require(try vault.hidden().first))
        try expectUnrecognizable(#require(try vault.hidden().first), formerly: whileOpen)
    }

    private func expectUnrecognizable(_ hidden: HiddenItem, formerly former: UInt64?) throws {
        let values = try hidden.url.resourceValues(forKeys: [.isApplicationKey, .contentTypeKey])
        #expect(values.isApplication == false)
        #expect(values.contentType?.conforms(to: .application) == false)
        #expect(!hidden.url.lastPathComponent.contains("Diary"))
        #expect(try inode(of: hidden.url) != former)
        #expect(hidden.name == "Diary 2.0")
    }

    /// 换外层文件夹时可能在任何一步断电，之后都要能完整恢复。
    @Test(arguments: 0...3) func interruptedRenewalLosesNothing(step: Int) throws {
        let app = try makeApp("Diary")
        try vault.hide(app.url)
        let hidden = try #require(try vault.hidden().first)
        let fresh = HiddenItem.freshBundle(in: hidden.folder)
        try "".write(to: hidden.url.appending(path: "Icon"), atomically: true, encoding: .utf8)
        try files.createDirectory(at: fresh, withIntermediateDirectories: false)
        for name in ["Contents", "Icon"].prefix(step) {
            try files.moveItem(at: hidden.url.appending(path: name), to: fresh.appending(path: name))
        }
        let quarantine = "01c1;6950a1b2;Safari;"
        // 旧外层删掉之前，属性应当已经抄到新外层上了。
        for folder in step == 3 ? [hidden.url, fresh] : [hidden.url] {
            try files.setAttributes([.posixPermissions: 0o750], ofItemAtPath: folder.fileSystemPath)
            #expect(
                setxattr(folder.fileSystemPath, "com.apple.quarantine", quarantine, quarantine.utf8.count, 0, 0) == 0)
        }
        if step == 3 { try files.removeItem(at: hidden.url) }

        try vault.restore(#require(try vault.hidden().first))

        let attributes = try files.attributesOfItem(atPath: app.url.fileSystemPath)
        #expect(attributes[.posixPermissions] as? Int == 0o750)
        var value = [UInt8](repeating: 0, count: quarantine.utf8.count)
        #expect(getxattr(app.url.fileSystemPath, "com.apple.quarantine", &value, value.count, 0, 0) == value.count)
        #expect(String(decoding: value, as: UTF8.self) == quarantine)
        #expect(try files.contentsOfDirectory(atPath: app.url.fileSystemPath).sorted() == ["Contents", "Icon"])
        #expect(try String(contentsOf: app.url.appending(path: "Contents/note.txt"), encoding: .utf8) == "Diary")
        #expect(try vault.hidden().isEmpty)
    }

    @Test func restoreNeverOverwritesAnAppAtTheOriginalPath() throws {
        try vault.hide(makeApp("Diary").url)
        let newer = try makeApp("Diary", note: "newer")
        let hidden = try #require(try vault.hidden().first)

        #expect(throws: VaultError.nameTaken) { try vault.restore(hidden) }

        #expect(try String(contentsOf: newer.url.appending(path: "Contents/note.txt"), encoding: .utf8) == "newer")
        #expect(try vault.hidden().count == 1)
        #expect(files.fileExists(atPath: hidden.url.fileSystemPath))
    }

    @Test func unsealMakesItLaunchableAndSealHidesItAgain() throws {
        let app = try makeApp("Diary")
        try vault.hide(app.url)
        let opened = try vault.unseal(#require(try vault.hidden().first))
        // 运行时仍在隐藏文件夹里，原位什么都没有；路径里的 Applications 让 App 以为自己装对了地方。
        #expect(!files.fileExists(atPath: app.url.fileSystemPath))
        #expect(opened.fileSystemPath.hasPrefix(library.appending(path: "store").fileSystemPath))
        #expect(opened.pathComponents.suffix(2) == ["Applications", "Diary.app"])

        // 用户可能在 App 打开期间把它固定到 Dock。
        desktop.tiles = [tile("Diary", at: opened)]
        let hidden = try #require(try vault.hidden().first)
        #expect(hidden.form == .openedApp)
        try vault.seal(hidden)

        #expect(try #require(try vault.hidden().first).form == .sealedApp)
        #expect(desktop.tiles.isEmpty)
        #expect(desktop.registered == ["-Diary.app", "-Diary.app"])
        #expect(desktop.forgotten == ["Diary.app", "Diary.app"])
        #expect(!files.fileExists(atPath: opened.fileSystemPath))
    }

    /// 登记里的路径是移走之前的，所以三次都要按当时的位置注销。
    @Test func helperAppsInsideAreUnregisteredToo() throws {
        let app = try makeApp("Diary")
        let paths = ["Contents/Library/LoginItems/Login.app", "Contents/Frameworks/K.framework/Versions/B/Updater.app"]
        for path in paths {
            try files.createDirectory(at: app.url.appending(path: path), withIntermediateDirectories: true)
        }
        // 框架里的 Current 链接指向同一份，不重复注销。
        try files.createSymbolicLink(
            atPath: app.url.appending(path: "Contents/Frameworks/K.framework/Versions/Current").fileSystemPath,
            withDestinationPath: "B")

        try vault.hide(app.url)
        let opened = try vault.unseal(#require(try vault.hidden().first))
        try vault.seal(#require(try vault.hidden().first))
        _ = try vault.unseal(#require(try vault.hidden().first))
        try vault.restore(#require(try vault.hidden().first))

        let expected = [app.url, opened, opened].flatMap { app in [app] + paths.map { app.appending(path: $0) } }
        #expect(desktop.unregistered.map(\.fileSystemPath).sorted() == expected.map(\.fileSystemPath).sorted())
        #expect(desktop.registered.last == "+Diary.app")
    }

    @Test func openedAppCanBeRestoredWithoutDuplicatingItsDockTile() throws {
        let app = try makeApp("Diary")
        desktop.tiles = [tile("Other"), tile("Diary")]
        try vault.hide(app.url)
        let opened = try vault.unseal(#require(try vault.hidden().first))
        desktop.tiles.insert(tile("Diary", at: opened), at: 0)

        try vault.restore(#require(try vault.hidden().first))

        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(desktop.labels == ["Other", "Diary"])
        #expect(try vault.hidden().isEmpty)
    }

    /// 自更新会用新版本替换打开着的 App，重新藏好的应该是新版本。
    @Test func appUpdatedWhileOpenIsSealedInItsNewVersion() throws {
        let app = try makeApp("Diary")
        try vault.hide(app.url)
        let opened = try vault.unseal(#require(try vault.hidden().first))
        try files.removeItem(at: opened)
        try files.moveItem(at: makeApp("Diary", note: "2.0").url, to: opened)

        try vault.seal(#require(try vault.hidden().first))
        try vault.restore(#require(try vault.hidden().first))

        #expect(try String(contentsOf: app.url.appending(path: "Contents/note.txt"), encoding: .utf8) == "2.0")
    }

    /// App 在打开期间把自己卸载，或者隐藏刚开始就断电，都不能影响其他已隐藏的 App。
    @Test func leftoverFoldersAreIgnored() throws {
        try vault.hide(makeApp("Other").url)
        try vault.hide(makeApp("Diary").url)
        let opened = try vault.unseal(#require(try vault.hidden().last))
        try files.removeItem(at: opened)
        try files.createDirectory(at: library.appending(path: "store/empty"), withIntermediateDirectories: true)
        #expect(try vault.hidden().map(\.name) == ["Other"])
    }

    @Test func runningAppIsNeverMoved() throws {
        let app = try makeApp("Diary")
        let process = try launch(app.url)
        defer { process.terminate() }

        #expect(throws: VaultError.running) { try vault.hide(app.url) }
        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(try vault.hidden().isEmpty)
        #expect(process.isRunning)
    }

    @Test func runningHiddenAppStaysWhereItIs() throws {
        try vault.hide(makeApp("Diary").url)
        let process = try launch(vault.unseal(#require(try vault.hidden().first)))
        defer { process.terminate() }
        let opened = try #require(try vault.hidden().first)

        #expect(throws: VaultError.running) { try vault.seal(opened) }
        #expect(throws: VaultError.running) { try vault.restore(opened) }

        #expect(process.isRunning)
        #expect(files.fileExists(atPath: opened.url.fileSystemPath))
    }

    @Test func updaterCountsAsUsingTheApp() throws {
        try vault.hide(makeApp("Diary").url)
        _ = try vault.unseal(#require(try vault.hidden().first))
        let opened = try #require(try vault.hidden().first)
        let caches = "/Users/me/Library/Caches"

        #expect(RunningProcesses(paths: [opened.url.fileSystemPath + "/Contents/Frameworks/ShipIt"]).isUsing(opened))
        #expect(
            RunningProcesses(paths: [caches + "/test.Diary/org.sparkle-project.Sparkle/Autoupdate"]).isUsing(opened))
        #expect(!RunningProcesses(paths: [caches + "/test.Diary2/Autoupdate", "/bin/sh"]).isUsing(opened))
    }

    func launch(_ app: URL) throws -> Process {
        let executable = app.appending(path: "Contents/MacOS/Diary")
        try files.createDirectory(at: executable.deletingLastPathComponent(), withIntermediateDirectories: true)
        // 系统自带的程序复制到别处会被 macOS 杀掉，只能现编一个。
        let source = root.appending(path: "main.c")
        try "#include <unistd.h>\nint main(void) { sleep(30); }".write(to: source, atomically: true, encoding: .utf8)
        try Process.run(
            URL(filePath: "/usr/bin/clang"), arguments: [source.fileSystemPath, "-o", executable.fileSystemPath]
        )
        .waitUntilExit()
        return try Process.run(executable, arguments: [])
    }

    @Test func hiddenAppsKeepTheOrderTheyWereAdded() throws {
        for name in ["Zed", "Alpha", "Mid"] { try vault.hide(makeApp(name).url) }
        #expect(try vault.hidden().map(\.name) == ["Zed", "Alpha", "Mid"])
    }

    @Test func restoringTheLatestFirstKeepsTheDockOrder() throws {
        desktop.tiles = [tile("Zed"), tile("Alpha"), tile("Mid")]
        for name in ["Zed", "Alpha", "Mid"] { try vault.hide(makeApp(name).url) }
        for app in try Vault.restorationOrder(vault.hidden()) { try vault.restore(app) }
        #expect(desktop.labels == ["Zed", "Alpha", "Mid"])
    }

    /// 排队期间 App 可能被打开过又移出，手上的记录是旧的。
    @Test func staleItemsAreLookedUpAgain() async throws {
        let app = try makeApp("Diary")
        try vault.hide(app.url)
        let sealed = try #require(try vault.hidden().first)
        _ = try vault.unseal(sealed)

        try vault.restore(sealed)
        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(try vault.hidden().isEmpty)

        try vault.restore(sealed)
        try vault.sealIfIdle(sealed)
        try await vault.open(sealed)
        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(try vault.hidden().isEmpty)
    }

    @Test func onlyIdleAppsAreSealed() throws {
        try vault.hide(makeApp("Diary").url)
        try vault.hide(makeApp("Other").url)
        let process = try launch(vault.unseal(#require(try vault.hidden().first)))
        defer { process.terminate() }
        _ = try vault.unseal(#require(try vault.hidden().last))
        #expect(try vault.opened().map(\.name) == ["Diary", "Other"])

        try vault.sealIfIdle(#require(try vault.opened().first))
        try vault.sealIdleApps()

        #expect(try vault.opened().map(\.name) == ["Diary"])
        #expect(process.isRunning)
    }

    @Test func appMustBeIdleTwiceInARowBeforeSealing() throws {
        try vault.hide(makeApp("Diary").url)
        let bundle = try vault.unseal(#require(try vault.hidden().first))
        let opened = try vault.opened()
        let running = RunningProcesses(paths: [bundle.fileSystemPath + "/Contents/MacOS/Diary"])
        let none = RunningProcesses(paths: [])
        var idle = IdleApps()

        #expect(idle.check(opened, none).isEmpty)
        #expect(idle.check(opened, running).isEmpty)
        #expect(idle.check(opened, none).isEmpty)
        #expect(idle.check(opened, none).map(\.name) == ["Diary"])
    }

    @Test func restoreReportsAMissingFolderAndKeepsTheApp() throws {
        let app = try makeApp("Diary")
        try vault.hide(app.url)
        try files.removeItem(at: applications)
        let hidden = try #require(try vault.hidden().first)
        #expect(throws: VaultError.folderMissing(applications.fileSystemPath)) { try vault.restore(hidden) }
        #expect(files.fileExists(atPath: hidden.url.fileSystemPath))
    }

    /// 里面有不可写的文件夹时，内容只能移走一部分，之后既打不开也移不出。所以一开始就要拒绝。
    @Test func appThatCannotBeFullyMovedIsRefused() throws {
        let app = try makeApp("Diary")
        let contents = app.url.appending(path: "Contents")
        try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: contents.fileSystemPath)
        defer { try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: contents.fileSystemPath) }

        #expect(throws: VaultError.blocked(.needsAdministrator)) { try vault.hide(app.url) }

        #expect(files.fileExists(atPath: contents.appending(path: "note.txt").fileSystemPath))
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func damagedRecordDoesNotAffectOthers() throws {
        try vault.hide(makeApp("Other").url)
        try vault.hide(makeApp("Diary").url)
        let damaged = try #require(try vault.hidden().last)
        try Data().write(to: HiddenItem.recordFile(in: damaged.folder))

        #expect(try vault.hidden().map(\.name) == ["Other"])
        #expect(try vault.unreadable().map(\.lastPathComponent) == [damaged.id])
        #expect(files.fileExists(atPath: damaged.url.fileSystemPath))
    }

    /// 本体放回后某一步失败，其余步骤照常完成，不留下空的隐藏文件夹。
    @Test func restoreFinishesEvenIfRegistrationFails() throws {
        let app = try makeApp("Diary")
        desktop.tiles = [tile("Diary")]
        try vault.hide(app.url)
        desktop.isRegistrationBroken = true

        #expect(throws: VaultError.desktopNotUpdated) { try vault.restore(#require(try vault.hidden().first)) }

        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(desktop.labels == ["Diary"])
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func linksAndAppContentsAreRefused() throws {
        let app = try makeApp("Diary")
        let helper = app.url.appending(path: "Contents/Helper.app", directoryHint: .isDirectory)
        try files.createDirectory(at: helper, withIntermediateDirectories: true)
        let link = applications.appending(path: "Link.app")
        try files.createSymbolicLink(at: link, withDestinationURL: app.url)
        for url in [helper, link, applications.appending(path: "Gone.app")] {
            #expect(throws: VaultError.unsupported) { try vault.hide(url) }
        }
    }

    @Test func systemAppsAreRefused() {
        #expect(throws: VaultError.blocked(.needsAdministrator)) {
            try vault.check(URL(filePath: "/System/Applications/Calculator.app"))
        }
    }

    @Test func appsWithObstaclesAreRefused() throws {
        let service = try makeApp("Cleaner")
        let network = try makeApp("Network")
        try files.createDirectory(
            at: network.url.appending(path: "Contents/Library/SystemExtensions"), withIntermediateDirectories: true)
        try PropertyListSerialization
            .data(
                fromPropertyList: ["Label": "x", "WatchPaths": [service.url.fileSystemPath]], format: .xml, options: 0
            )
            .write(to: launchd.appending(path: "x.plist"))

        #expect(throws: VaultError.blocked(.backgroundService)) { try vault.hide(service.url) }
        #expect(throws: VaultError.blocked(.systemExtension)) { try vault.hide(network.url) }
        #expect(files.fileExists(atPath: service.url.fileSystemPath))
        #expect(files.fileExists(atPath: network.url.fileSystemPath))
    }

    @Test func failedMoveLeavesTheAppAndNoLeftovers() throws {
        let app = try makeApp("Diary")
        desktop.tiles = [tile("Diary")]
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: applications.fileSystemPath)
        defer { try? files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: applications.fileSystemPath) }

        #expect(throws: VaultError.blocked(.needsAdministrator)) { try vault.hide(app.url) }

        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(desktop.labels == ["Diary"])
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func lockedItemsAreRefusedAndStayInPlace() throws {
        let app = try makeApp("Diary")
        let document = applications.appending(path: "note.txt")
        try "note".write(to: document, atomically: true, encoding: .utf8)
        let inner = try makeApp("Other")
        let locked = [app.url, document, inner.url.appending(path: "Contents")].map(\.fileSystemPath)
        for path in locked { #expect(chflags(path, UInt32(UF_IMMUTABLE)) == 0) }
        // 不解除的话临时目录删不掉。
        defer { for path in locked { chflags(path, 0) } }

        for url in [app.url, document, inner.url] {
            #expect(throws: VaultError.blocked(.locked)) { try vault.hide(url) }
            #expect(files.fileExists(atPath: url.fileSystemPath))
        }
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func fileLockedWhileHiddenCanBeRemovedAfterUnlocking() throws {
        let document = applications.appending(path: "note.txt")
        try "note".write(to: document, atomically: true, encoding: .utf8)
        try vault.hide(document)
        let hidden = try #require(try vault.hidden().first)
        let path = hidden.url.fileSystemPath
        #expect(chflags(path, UInt32(UF_IMMUTABLE)) == 0)
        defer { chflags(path, 0) }

        #expect(throws: VaultError.blocked(.locked)) { try vault.restore(hidden) }
        #expect(files.fileExists(atPath: path))

        #expect(chflags(path, 0) == 0)
        try vault.restore(hidden)
        #expect(files.fileExists(atPath: document.fileSystemPath))
    }

    /// 本体已经移进仓库、图标还没去掉时中断，移出后 Dock 和侧边栏里都只能有一份。
    @Test(arguments: [true, false]) func restoreReplacesIconsLeftByAnInterruptedHide(isApp: Bool) throws {
        let url: URL
        if isApp {
            url = try makeApp("Diary").url
        } else {
            url = applications.appending(path: "note.txt")
            try "note".write(to: url, atomically: true, encoding: .utf8)
        }
        let tiles = [tile("Other"), tile("Diary", at: url), tile("Third")]
        let sidebar = ["/before", url.fileSystemPath, "/after"]
        if isApp { desktop.tiles = tiles } else { desktop.documentTiles = tiles }
        desktop.sidebar = sidebar
        try vault.hide(url)
        if isApp { desktop.tiles = tiles } else { desktop.documentTiles = tiles }
        desktop.sidebar = sidebar

        try vault.restore(#require(try vault.hidden().first))

        #expect((isApp ? desktop.labels : desktop.documentLabels) == ["Other", "Diary", "Third"])
        #expect(desktop.sidebar == sidebar)
    }

    @Test func unreadableDockIsLeftAlone() throws {
        try vault.hide(makeApp("Diary").url)
        desktop.isReadable = false
        try vault.restore(#require(try vault.hidden().first))
        #expect(desktop.writes == 0)
    }

    func makeApp(_ name: String, note: String? = nil) throws -> VisibleItem {
        let url = applications.appending(path: "\(name).app", directoryHint: .isDirectory)
        try files.createDirectory(at: url.appending(path: "Contents"), withIntermediateDirectories: true)
        try (note ?? name).write(to: url.appending(path: "Contents/note.txt"), atomically: true, encoding: .utf8)
        try PropertyListSerialization
            .data(
                fromPropertyList: ["CFBundleIdentifier": "test.\(name)", "CFBundlePackageType": "APPL"], format: .xml,
                options: 0
            )
            .write(to: url.appending(path: "Contents/Info.plist"))
        // 真实的 App 都带这个文件，系统靠它识别扩展名不是 .app 的 App。
        try "APPL????".write(to: url.appending(path: "Contents/PkgInfo"), atomically: true, encoding: .utf8)
        return try #require(VisibleItem(url: url))
    }

    func tile(_ name: String, at url: URL? = nil) -> [String: Any] {
        let url = url ?? applications.appending(path: "\(name).app", directoryHint: .isDirectory)
        return ["tile-data": ["file-label": name, "file-data": ["_CFURLString": url.absoluteString]]]
    }

    func inode(of url: URL) throws -> UInt64? {
        try files.attributesOfItem(atPath: url.fileSystemPath)[.systemFileNumber] as? UInt64
    }
}
