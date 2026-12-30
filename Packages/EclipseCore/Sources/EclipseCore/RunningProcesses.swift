public import Foundation

/// 某一时刻所有进程的可执行文件路径，以及参数里 App 内部的路径。
/// 包含 App 内的 helper 和脚本，它们不会出现在 NSWorkspace 的列表里。
public struct RunningProcesses: Sendable {
    private let paths: [String]

    public init() {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        // 参数可能很长，缓冲区按系统上限分配，所有进程共用一个。
        var buffer = [UInt8](repeating: 0, count: Self.argumentLimit)
        paths = pids.prefix(Int(max(count, 0))).flatMap { pid in
            [Self.executablePath(of: pid)].compactMap(\.self) + Self.bundleArguments(of: pid, into: &buffer)
        }
        .map(AppTranslocation.originalPath(of:))
    }

    init(paths: [String]) {
        self.paths = paths
    }

    private static func executablePath(of pid: pid_t) -> String? {
        var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
    }

    /// 主程序是脚本的 App，可执行文件是解释器，只有参数里有 App 内部的路径。别的用户的进程读不到，跳过。
    /// 只收 App 内部的绝对路径，免得用编辑器打开文件夹里的文件也算成「有程序在运行」。
    private static func bundleArguments(of pid: pid_t, into buffer: inout [UInt8]) -> [String] {
        var name = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = buffer.count
        guard sysctl(&name, u_int(name.count), &buffer, &size, nil, 0) == 0 else { return [] }
        return arguments(in: buffer.prefix(size)).filter { $0.hasPrefix("/") && $0.contains(".app/Contents/") }
    }

    private static var argumentLimit: Int {
        var name = [CTL_KERN, KERN_ARGMAX]
        var limit: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctl(&name, u_int(name.count), &limit, &size, nil, 0) == 0 ? Int(limit) : 1 << 20
    }

    /// 解析 `KERN_PROCARGS2` 的数据，返回可执行文件路径和各个参数，不含环境变量。数据不完整时返回空数组。
    ///
    /// 依次是 4 字节的参数个数、可执行文件路径、补齐用的若干个 0、参数和环境变量，字符串以 0 结尾。
    /// 第一个参数是空字符串时，分不清它和补齐的 0，会多读一个环境变量。最多误判成还在运行，不会漏判。
    static func arguments(in buffer: some Collection<UInt8>) -> [String] {
        let header = Array(buffer.prefix(4))
        guard header.count == 4 else { return [] }
        let count = header.withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) }
        var rest = buffer.dropFirst(4)
        func next() -> String? {
            guard let end = rest.firstIndex(of: 0) else { return nil }
            defer { rest = rest[rest.index(after: end)...] }
            return String(decoding: rest[..<end], as: UTF8.self)
        }
        guard count >= 0, let executable = next() else { return [] }
        rest = rest.drop { $0 == 0 }
        var result = [executable]
        for _ in 0..<count {
            guard let argument = next() else { return [] }
            result.append(argument)
        }
        return result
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
