public import Foundation

/// 已隐藏的 App、文件或文件夹。每一项占仓库里的一个文件夹，内含本体和恢复所需的记录，App 还有一份图标。
public struct HiddenItem: Identifiable, Sendable {
    struct Record: Codable {
        let originalPath: String
        let bundleIdentifier: String?
        let dockIndex: Int?
        let dockTile: Data?
        let sidebarIndex: Int?
    }

    enum Form {
        /// 藏好的 App，系统认不出它是 App。
        case sealedApp
        /// 打开着的 App，或者退出后还没来得及重新藏好。
        case openedApp
        /// 文件或文件夹。始终保持原名，随时可以打开。
        case document
    }

    let folder: URL
    let record: Record
    let form: Form
    /// 本体现在的位置。
    public let url: URL

    public var id: String { folder.lastPathComponent }
    public var isApp: Bool { category == .app }
    /// App 不显示扩展名，文件显示，和访达的默认习惯一致。
    public var name: String { isApp ? original.deletingPathExtension().lastPathComponent : url.lastPathComponent }
    public var appIcon: URL { Self.iconFile(in: folder) }

    /// 移出后的位置。文件在打开期间可能被改了名，以现在的名字为准。
    var destination: URL {
        isApp ? original : original.deletingLastPathComponent().appending(path: url.lastPathComponent)
    }

    /// 打开期间没改过名，也不是别的 App 留在旁边的文件。
    var hasOriginalName: Bool { destination.fileSystemPath == original.fileSystemPath }

    private var original: URL { URL(filePath: record.originalPath) }

    /// 文件夹里没有本体时返回 nil，例如隐藏刚开始就中断，或者 App 在打开期间把自己卸载了。
    init?(folder: URL) throws {
        let files = FileManager.default
        func names(in directory: URL) throws -> [String] {
            files.fileExists(atPath: directory.fileSystemPath)
                ? try files.contentsOfDirectory(atPath: directory.fileSystemPath) : []
        }
        let sealed = Self.sealedBundle(in: folder)
        let opened = Self.openedFolder(in: folder)
        let documents = Self.documentFolder(in: folder)
        if [sealed, Self.freshBundle(in: folder)].contains(where: { files.fileExists(atPath: $0.fileSystemPath) }) {
            (form, url) = (.sealedApp, sealed)
        } else if let name = try names(in: opened).first(where: { $0.hasSuffix(".app") }) {
            (form, url) = (.openedApp, opened.appending(path: name, directoryHint: .isDirectory))
        } else if let name = try Self.document(among: names(in: documents), record: Self.recordFile(in: folder)) {
            (form, url) = (.document, documents.appending(path: name))
        } else {
            return nil
        }
        self.folder = folder
        record = try Self.readRecord(Self.recordFile(in: folder))
    }

    /// 打开文件的 App 可能在旁边留下别的文件，所以优先认原名，其次才是改过名的。
    private static func document(among names: [String], record: URL) throws -> String? {
        let candidates = names.filter { $0 != ".DS_Store" }.sorted()
        guard !candidates.isEmpty else { return nil }
        let original = URL(filePath: try readRecord(record).originalPath).lastPathComponent
        return candidates.first { $0 == original } ?? candidates.first { !$0.hasPrefix(".") } ?? candidates.first
    }

    private static func readRecord(_ file: URL) throws -> Record {
        try PropertyListDecoder().decode(Record.self, from: Data(contentsOf: file))
    }
}

extension HiddenItem {
    static func recordFile(in folder: URL) -> URL { folder.appending(path: "record.plist") }
    static func iconFile(in folder: URL) -> URL { folder.appending(path: "icon.png") }

    /// 藏好后的 App 本体。
    ///
    /// 带有 PkgInfo 的文件夹，用系统不认识的扩展名仍会被当成 App。`.bundle` 是系统认识的另一种类型，
    /// 登记表拒收它，也不会去里面找辅助 App。文件名里不含 App 的名字，按名字搜不到。
    static func sealedBundle(in folder: URL) -> URL {
        folder.appending(path: "app.bundle", directoryHint: .isDirectory)
    }

    /// 更换外层文件夹时的临时位置，见 `OuterFolder.renew(in:)`。
    static func freshBundle(in folder: URL) -> URL {
        folder.appending(path: "fresh.bundle", directoryHint: .isDirectory)
    }

    /// 打开期间 App 所在的文件夹。
    ///
    /// 很多 App 启动时检查自己在不在「应用程序」里，不在就要求搬家。Electron 和 LetsMove 只看路径中
    /// 有没有一层叫 Applications，所以必须用这个名字。
    static func openedFolder(in folder: URL) -> URL {
        folder.appending(path: "Applications", directoryHint: .isDirectory)
    }

    /// 文件和文件夹单独放一层，免得和 Eclipse 自己的文件重名。
    static func documentFolder(in folder: URL) -> URL {
        folder.appending(path: "Files", directoryHint: .isDirectory)
    }
}
