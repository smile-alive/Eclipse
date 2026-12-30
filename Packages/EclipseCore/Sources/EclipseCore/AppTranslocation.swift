import Foundation

/// 带下载标记又没被用户挪过的 App，系统会从一个随机位置运行它（App Translocation）。
/// 进程路径和 `bundleURL` 指向那个位置，要换回原路径才认得出是哪个 App。
enum AppTranslocation {
    private typealias CreateOriginalPath =
        @convention(c) (CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Unmanaged<CFURL>?

    /// 没有公开头文件，运行时查找，找不到就按原样用。
    private static let createOriginalPath: CreateOriginalPath? =
        dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY)
        .flatMap { dlsym($0, "SecTranslocateCreateOriginalPathForURL") }
        .map { unsafeBitCast($0, to: CreateOriginalPath.self) }

    static func originalPath(of path: String) -> String {
        originalPath(of: path, resolve: systemOriginal)
    }

    static func originalPath(of path: String, resolve: (URL) -> URL?) -> String {
        // 形如 .../AppTranslocation/<UUID>/d/X.app/...，App 是 d 下面的那一层。
        guard let marker = path.range(of: "/AppTranslocation/"),
            let directory = path[marker.upperBound...].range(of: "/d/")
        else { return path }
        let end = path[directory.upperBound...].firstIndex(of: "/") ?? path.endIndex
        guard let original = resolve(URL(filePath: String(path[..<end]))) else { return path }
        return original.fileSystemPath + path[end...]
    }

    static func systemOriginal(_ url: URL) -> URL? {
        createOriginalPath?(url as CFURL, nil)?.takeRetainedValue() as URL?
    }
}
