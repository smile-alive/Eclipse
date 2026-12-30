import Foundation

public enum Obstacle: Sendable {
    case itself
    /// 系统扩展要求 App 留在 /Applications。
    case systemExtension
    /// 文件夹里有 App。文件夹里的 App 会继续留在系统登记表里，藏不住。
    case containsApp
    /// 系统和其他 App 依赖的文件夹，例如「文稿」和资源库里的内容。移走会让它们丢失设置或数据。
    case protectedFolder
    /// launchd 配置写死了路径，移走会让后台服务失效，有的还会触发自动卸载。
    case backgroundService
    /// 归 root 所有，当前用户无权移动。
    case needsAdministrator
    /// 移出云盘等于在云端和其他设备上删除。
    case inCloud
    /// 跨卷移动只能先复制再删除，不能保证数据安全。
    case onAnotherVolume
    /// 访达「显示简介」里的「已锁定」。
    case locked

    /// `library` 是仓库所在的资源库文件夹。
    static func find(for item: VisibleItem, launchdStrings: [String], library: URL) throws -> Obstacle? {
        let files = FileManager.default
        if item.kind == .app {
            if let own = Bundle.main.bundleIdentifier, item.bundleIdentifier == own { return .itself }
            if files.fileExists(atPath: item.url.appending(path: "Contents/Library/SystemExtensions").fileSystemPath) {
                return .systemExtension
            }
        }
        if files.isUbiquitousItem(at: item.url) || isCloudStorage(item.url, library: library) { return .inCloud }
        if isProtected(item.url, library: library) { return .protectedFolder }
        if launchdStrings.contains(where: { mentions(item.url.fileSystemPath, in: $0) }) { return .backgroundService }
        let attributes = try files.attributesOfItem(atPath: item.url.fileSystemPath)
        guard (attributes[.ownerAccountID] as? NSNumber)?.uint32Value == getuid() else { return .needsAdministrator }
        let volume = try files.attributesOfItem(atPath: library.fileSystemPath)[.systemNumber] as? NSNumber
        guard attributes[.systemNumber] as? NSNumber == volume else { return .onAnotherVolume }
        return isLocked(item.url.fileSystemPath) ? .locked : nil
    }

    /// 带用户或系统的锁定标记，系统不允许移动。链接看它自身。
    static func isLocked(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 && info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) != 0
    }

    /// 文件夹里直接放着 App。只看第一层，避免扫描很大的文件夹。
    static func containsApp(_ folder: URL) throws -> Bool {
        do {
            return try FileManager.default.contentsOfDirectory(atPath: folder.fileSystemPath).contains {
                $0.hasSuffix(".app")
            }
        } catch CocoaError.fileReadNoPermission {
            throw VaultError.notPermitted(.filesAndFolders)
        }
    }

    /// `directories` 里所有 launchd 配置中的字符串。读不了任何一个文件都会抛错，避免漏掉依赖后误移 App。
    static func launchdStrings(in directories: [URL]) throws -> [String] {
        try directories
            .filter { FileManager.default.fileExists(atPath: $0.fileSystemPath) }
            .flatMap { try FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) }
            .filter { $0.pathExtension == "plist" }
            .flatMap { file in
                let data = try Data(contentsOf: file)
                guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) else {
                    return [String(decoding: data, as: UTF8.self)]
                }
                return strings(in: plist)
            }
    }

    private static func strings(in value: Any) -> [String] {
        switch value {
        case let string as String: [string]
        case let array as [Any]: array.flatMap(strings)
        case let dictionary as [String: Any]: dictionary.keys + dictionary.values.flatMap(strings)
        default: []
        }
    }

    /// `path` 后面紧跟着别的名字字符时是另一个文件，例如 `/a/note` 和 `/a/notebook`。
    private static func mentions(_ path: String, in text: String) -> Bool {
        text.ranges(of: path).contains { range in
            guard range.upperBound < text.endIndex else { return true }
            let next = text[range.upperBound]
            return !(next.isLetter || next.isNumber || "-_.".contains(next))
        }
    }

    /// 第三方云盘（Dropbox、Google Drive 等）的文件不一定被标成云端文件，所以再按位置判断。
    private static func isCloudStorage(_ url: URL, library: URL) -> Bool {
        ["CloudStorage", "Mobile Documents"].contains { isInside(url, library.appending(path: $0)) }
    }

    private static func isProtected(_ url: URL, library: URL) -> Bool {
        let standard: [URL] = [
            .desktopDirectory, .documentsDirectory, .downloadsDirectory, .moviesDirectory, .musicDirectory,
            .picturesDirectory, .sharedPublicDirectory, .userApplicationDirectory,
        ]
        return isInside(url, library) || isInside(library, url)
            || standard.contains { $0.fileSystemPath == url.fileSystemPath }
    }

    private static func isInside(_ url: URL, _ folder: URL) -> Bool {
        url.fileSystemPath == folder.fileSystemPath || url.fileSystemPath.hasPrefix(folder.fileSystemPath + "/")
    }
}

extension URL {
    /// `~/Applications`，网页 App 的默认位置。
    fileprivate static var userApplicationDirectory: URL { .homeDirectory.appending(path: "Applications") }
}
