public import Foundation

/// 磁盘上还没有隐藏的 App、文件或文件夹。
public struct VisibleItem: Sendable, Equatable {
    public enum Kind: Sendable { case app, file, folder }

    public let url: URL
    /// 磁盘上原样的路径。URL 会改变 é 这类字符的编码，用它还原的文件名看着一样，字节却不同。
    let storedPath: String
    public let kind: Kind
    /// 只有 App 有。
    public let bundleIdentifier: String?

    /// 不存在、是符号链接，或者在 App 包里面时返回 nil。
    /// /Applications 里的符号链接指向系统 App（如 Safari），App 包里的东西移走会弄坏那个 App。
    public init?(url: URL) {
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .canonicalPathKey]),
            values.isSymbolicLink != true, let isDirectory = values.isDirectory, let path = values.canonicalPath
        else { return nil }
        // 进程、launchd 和 Dock 里记的都是规范路径，写法不一致会漏判正在运行的 App。
        let url = URL(filePath: path, directoryHint: isDirectory ? .isDirectory : .notDirectory)
        guard !url.pathComponents.dropLast().contains(where: { $0.hasSuffix(".app") }) else { return nil }
        // 访达自己的文件，每个文件夹都可能有。仓库里的会被当成访达留下的，藏了也列不出来。
        guard url.lastPathComponent != ".DS_Store" else { return nil }
        self.url = url
        storedPath = path
        guard isDirectory, url.pathExtension == "app" else {
            kind = isDirectory ? .folder : .file
            bundleIdentifier = nil
            return
        }
        kind = .app
        // 不用 Bundle：它按路径缓存，同一位置换了 App 后仍返回旧的标识符。
        let info = CFBundleCopyInfoDictionaryForURL(url as CFURL) as? [String: Any]
        bundleIdentifier = info?[kCFBundleIdentifierKey as String] as? String
    }
}
