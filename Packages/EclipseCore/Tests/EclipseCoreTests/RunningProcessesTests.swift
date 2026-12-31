import Foundation
import Testing

@testable import EclipseCore

extension VaultTests {
    @Test func runningScriptAppIsNeverMoved() throws {
        let app = try makeApp("Diary")
        try writeScript(in: app.url)
        let script = try runScript(in: app.url)
        defer { script.process.terminate() }

        #expect(throws: VaultError.running) { try vault.hide(app.url) }
        #expect(files.fileExists(atPath: app.url.fileSystemPath))
        #expect(try vault.hidden().isEmpty)
    }

    @Test func openedScriptAppStaysWhileItRuns() throws {
        let app = try makeApp("Diary")
        try writeScript(in: app.url)
        try vault.hide(app.url)
        let bundle = try vault.unseal(#require(try vault.hidden().first))
        let script = try runScript(in: bundle)
        defer { script.process.terminate() }
        let opened = try #require(try vault.hidden().first)

        try vault.sealIfIdle(opened)
        #expect(throws: VaultError.running) { try vault.restore(opened) }

        #expect(try vault.hidden().first?.form == .openedApp)
        #expect(files.fileExists(atPath: bundle.fileSystemPath))
    }

    private func writeScript(in app: URL) throws {
        let script = app.appending(path: "Contents/MacOS/Diary")
        try files.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        // read 是内建命令，结束脚本不会留下子进程。
        try "#!/bin/sh\nread line\n".write(to: script, atomically: true, encoding: .utf8)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.fileSystemPath)
    }

    /// 返回的 `input` 要一直留着，它关闭时脚本就退出了。
    private func runScript(in app: URL) throws -> (process: Process, input: Pipe) {
        let process = Process()
        let input = Pipe()
        // 直接运行脚本时，Process 会去掉路径开头的 /private，和临时目录的真实路径对不上。
        // 交给 bash 运行，参数原样传过去，进程的样子和系统按 #! 启动时一样。
        // 不用 sh：它启动后马上换成 bash，切换的几毫秒里读不到参数，测试会偶尔失败。
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [app.appending(path: "Contents/MacOS/Diary").fileSystemPath]
        process.standardInput = input
        try process.run()
        return (process, input)
    }
}

struct ProcessArgumentsTests {
    /// 按 `KERN_PROCARGS2` 的格式拼数据。
    private func data(_ executable: String, _ arguments: [String], environment: [String] = []) -> [UInt8] {
        var data = withUnsafeBytes(of: Int32(arguments.count)) { Array($0) }
        data += Array(executable.utf8) + [0, 0, 0]
        for string in arguments + environment { data += Array(string.utf8) + [0] }
        return data
    }

    @Test func readsTheExecutableAndArgumentsButNotTheEnvironment() {
        let data = data(
            "/bin/bash", ["/bin/sh", "", "/a/X.app/Contents/MacOS/run"],
            environment: ["APP=/a/Y.app/Contents/MacOS/Y"])
        #expect(
            RunningProcesses.arguments(in: data) == ["/bin/bash", "/bin/sh", "", "/a/X.app/Contents/MacOS/run"])
    }

    @Test func incompleteDataGivesNothing() {
        let complete = data("/bin/sh", ["/bin/sh", "-c"])
        for length in [0, 3, 4, 8, complete.count - 1] {
            #expect(RunningProcesses.arguments(in: complete.prefix(length)).isEmpty)
        }
    }
}

struct AppTranslocationTests {
    private let translocated = "/private/var/folders/a/T/AppTranslocation/1F/d/X.app/Contents/MacOS/X"

    @Test func translocatedPathIsMappedBackToTheOriginalApp() {
        let path = AppTranslocation.originalPath(of: translocated) { app in
            #expect(app.fileSystemPath == "/private/var/folders/a/T/AppTranslocation/1F/d/X.app")
            return URL(filePath: "/Applications/X.app", directoryHint: .isDirectory)
        }
        #expect(path == "/Applications/X.app/Contents/MacOS/X")
    }

    @Test func pathIsKeptWhenTheOriginalIsUnknown() {
        #expect(AppTranslocation.originalPath(of: translocated) { _ in nil } == translocated)
    }

    @Test func ordinaryPathIsNotLookedUp() {
        let path = "/Applications/X.app/Contents/MacOS/X"
        #expect(AppTranslocation.originalPath(of: path) { _ in URL(filePath: "/wrong") } == path)
    }

    @Test func systemLookupAcceptsAnOrdinaryPath() {
        let app = URL(filePath: "/System/Applications/Calculator.app")
        #expect(AppTranslocation.systemOriginal(app)?.fileSystemPath ?? app.fileSystemPath == app.fileSystemPath)
    }
}
