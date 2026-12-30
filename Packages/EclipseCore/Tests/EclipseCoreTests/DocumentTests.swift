import Foundation
import Testing

@testable import EclipseCore

extension VaultTests {
    @Test func fileComesBackUnchanged() throws {
        let file = try makeFile("报价 2.0.pdf", text: "v1")
        let number = try inode(of: file)
        desktop.documentTiles = [tile("Downloads", at: root), tile("报价", at: file)]
        desktop.sidebar = ["/a", file.fileSystemPath, "/b"]

        try vault.hide(file)

        #expect(!files.fileExists(atPath: file.fileSystemPath))
        #expect(desktop.documentLabels == ["Downloads"])
        #expect(desktop.sidebar == ["/a", "/b"])
        #expect(desktop.forgotten == ["报价 2.0.pdf"])
        #expect(desktop.registered.isEmpty)
        let hidden = try #require(try vault.hidden().first)
        #expect(!hidden.isApp)
        #expect(hidden.name == "报价 2.0.pdf")
        #expect(try vault.unseal(hidden) == hidden.url)
        vault.forgetRecents([hidden])
        #expect(desktop.forgotten == ["报价 2.0.pdf", "报价 2.0.pdf"])

        try vault.restore(hidden)

        #expect(try inode(of: file) == number)
        #expect(try String(contentsOf: file, encoding: .utf8) == "v1")
        #expect(desktop.documentLabels == ["Downloads", "报价"])
        #expect(desktop.sidebar == ["/a", file.fileSystemPath, "/b"])
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func folderComesBackWithItsContents() throws {
        let file = try makeFile("照片/海边/1.jpg", text: "sea")
        let folder = root.appending(path: "照片")

        try vault.hide(folder)
        #expect(!files.fileExists(atPath: folder.fileSystemPath))
        #expect(try vault.hidden().map(\.name) == ["照片"])
        try vault.restore(#require(try vault.hidden().first))

        #expect(try String(contentsOf: file, encoding: .utf8) == "sea")
    }

    /// 编辑器保存时常常写一个新文件再替换旧的，也可能让用户改名，还可能在旁边留下临时文件。
    @Test func editsMadeWhileHiddenAreKept() throws {
        let file = try makeFile("note.txt", text: "old")
        desktop.sidebar = [file.fileSystemPath]
        try vault.hide(file)
        let hidden = try #require(try vault.hidden().first)
        try files.removeItem(at: hidden.url)
        try "new".write(to: hidden.url, atomically: true, encoding: .utf8)
        try "".write(
            to: hidden.url.deletingLastPathComponent().appending(path: ".~lock"), atomically: true, encoding: .utf8)
        #expect(try vault.hidden().map(\.name) == ["note.txt"])

        let renamed = hidden.url.deletingLastPathComponent().appending(path: "diary.txt")
        try files.moveItem(at: hidden.url, to: renamed)
        try vault.restore(#require(try vault.hidden().first))

        #expect(try String(contentsOf: root.appending(path: "diary.txt"), encoding: .utf8) == "new")
        // 不是 Eclipse 写的文件不删，留在列表里由用户处理。
        #expect(try vault.hidden().map(\.name) == [".~lock"])
        // 侧边栏的位置属于原来的文件，不给旁边留下的文件。
        try vault.restore(#require(try vault.hidden().first))
        #expect(desktop.sidebar.isEmpty)
    }

    @Test func finderSettingsFileIsRefused() throws {
        let file = try makeFile(".DS_Store")
        #expect(throws: VaultError.unsupported) { try vault.hide(file) }
    }

    @Test func finderLeftoversDoNotBlockCleanup() throws {
        let file = try makeFile("note.txt")
        try vault.hide(file)
        try vault.hide(makeApp("Diary").url)
        for item in try vault.hidden() {
            let body = try vault.unseal(item)
            for folder in [item.folder, body.deletingLastPathComponent()] {
                try "".write(to: folder.appending(path: ".DS_Store"), atomically: true, encoding: .utf8)
            }
        }
        for item in try vault.hidden() { try vault.restore(item) }
        #expect(try files.contentsOfDirectory(atPath: library.appending(path: "store").fileSystemPath).isEmpty)
    }

    @Test func cleanupKeepsFilesEclipseDidNotWrite() throws {
        try vault.hide(makeFile("note.txt"))
        let hidden = try #require(try vault.hidden().first)
        for name in [".DS_Store", "other.txt"] {
            try name.write(to: hidden.folder.appending(path: name), atomically: true, encoding: .utf8)
        }
        try vault.restore(hidden)
        #expect(
            try files.contentsOfDirectory(atPath: hidden.folder.fileSystemPath).sorted()
                == [".DS_Store", "other.txt", "record.plist"])
    }

    @Test func restoredFileNeverOverwritesAnother() throws {
        let file = try makeFile("note.txt", text: "hidden")
        try vault.hide(file)
        _ = try makeFile("note.txt", text: "newer")

        #expect(throws: VaultError.nameTaken) { try vault.restore(#require(try vault.hidden().first)) }

        #expect(try String(contentsOf: file, encoding: .utf8) == "newer")
        #expect(try String(contentsOf: #require(try vault.hidden().first).url, encoding: .utf8) == "hidden")
    }

    /// 移走这些会让系统或其他 App 丢设置、丢数据，或者在其他设备上删掉文件。
    @Test func foldersOthersDependOnAreRefused() throws {
        let inLibrary = try makeFile("Library/Preferences/x.plist")
        let inCloud = try makeFile("Library/CloudStorage/Dropbox/x.txt")
        for url in [root, library, inLibrary, .documentsDirectory, .downloadsDirectory] {
            #expect(throws: VaultError.blocked(.protectedFolder), "\(url.fileSystemPath)") { try vault.check(url) }
        }
        #expect(throws: VaultError.blocked(.inCloud)) { try vault.check(inCloud) }
    }

    @Test func folderWithAnAppOrARunningProgramIsRefused() throws {
        let app = try makeApp("Diary")
        #expect(throws: VaultError.blocked(.containsApp)) { try vault.hide(applications) }

        let tools = root.appending(path: "tools", directoryHint: .isDirectory)
        try files.createDirectory(at: tools, withIntermediateDirectories: true)
        let process = try launch(tools)
        defer { process.terminate() }
        #expect(throws: VaultError.inUse) { try vault.hide(tools) }
        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(files.fileExists(atPath: tools.fileSystemPath))
    }

    /// 后台服务用到的脚本不能移走，但名字只是开头相同的文件不受影响。
    @Test func onlyTheExactLaunchdPathIsRefused() throws {
        let script = try makeFile("sync")
        let similar = try makeFile("sync-notes.txt")
        try PropertyListSerialization
            .data(
                fromPropertyList: [
                    "ProgramArguments": ["/bin/sh", "-c", "\(similar.fileSystemPath)x; '\(script.fileSystemPath)' -v"]
                ],
                format: .xml, options: 0
            )
            .write(to: launchd.appending(path: "x.plist"))

        #expect(throws: VaultError.blocked(.backgroundService)) { try vault.check(script) }
        #expect(try vault.check(similar).kind == .file)
    }

    /// é 可以存成一个字符，也可以存成 e 加重音符号。移出后要和原来的字节一致，否则 Git 等工具会当成改了名。
    @Test(arguments: ["caf\u{E9}.txt", "cafe\u{301}.txt"]) func fileNameKeepsItsExactBytes(name: String) throws {
        let folder = root.appending(path: "names", directoryHint: .isDirectory)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        // 不经过 URL，它会改变编码。
        close(open(folder.fileSystemPath + "/" + name, O_CREAT | O_WRONLY, 0o600))

        try vault.hide(folder.appending(path: name))
        try vault.restore(#require(try vault.hidden().first))

        let names = try files.contentsOfDirectory(atPath: folder.fileSystemPath)
        #expect(names.map { Array($0.utf8) } == [Array(name.utf8)])
    }

    private func makeFile(_ path: String, text: String = "") throws -> URL {
        let url = root.appending(path: path)
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
