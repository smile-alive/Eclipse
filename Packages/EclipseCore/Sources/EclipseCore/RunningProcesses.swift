public import Foundation

/// 某一时刻所有进程的可执行文件路径。包含 App 内的 helper，它们不会出现在 NSWorkspace 的列表里。
public struct RunningProcesses: Sendable {
    private let paths: [String]

    public init() {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        paths = pids.prefix(Int(max(count, 0))).compactMap { pid in
            var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
            let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
            return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
        }
    }

    init(paths: [String]) {
        self.paths = paths
    }

    /// 有程序从 `url` 里面运行。`url` 可以是 App，也可以是普通文件夹。
    public func contains(inside url: URL) -> Bool {
        let prefix = url.fileSystemPath + "/"
        return paths.contains { $0.hasPrefix(prefix) }
    }

    /// App 在运行，或者退出后正在更新自己，这时移走会让更新失败。
    /// 常用的更新组件里，Squirrel 从 App 内部运行，Sparkle 从 `~/Library/Caches/<标识符>/` 运行。
    func isUsing(_ item: HiddenItem) -> Bool {
        if contains(inside: item.url) { return true }
        guard let identifier = item.record.bundleIdentifier else { return false }
        return paths.contains { $0.contains("/Library/Caches/\(identifier)/") }
    }
}
