import AppKit
import Testing

@testable import EclipseCore

/// App 收到「请退出」后不肯走，例如正在问要不要保存。用系统生成的 AppleScript applet 充当它。
extension VaultTests {
    @Test func appThatRefusesToQuitStaysInTheStore() async throws {
        let app = try await openStubbornApp()
        defer { app.stop() }

        let elapsed = await ContinuousClock().measure { await app.item.quit() }

        // 没收到请求也会等满 15 秒，所以要单独确认请求送到了。
        #expect(files.fileExists(atPath: app.asked.fileSystemPath))
        #expect(elapsed >= .seconds(14.5))
        #expect(elapsed < .seconds(30))
        #expect(app.process.isRunning)
        #expect(throws: VaultError.running) { try app.vault.restore(app.item) }
        #expect(files.fileExists(atPath: app.item.url.fileSystemPath))
        #expect(!files.fileExists(atPath: app.original.fileSystemPath))
        let hidden = try app.vault.hidden()
        #expect(hidden.map(\.id) == [app.item.id])
        #expect(hidden.first?.form == .openedApp)
    }

    @Test func appThatQuitsAfterAWhileIsRestored() async throws {
        let app = try await openStubbornApp()
        defer { app.stop() }
        // 相当于用户过几秒在提示里点了「保存」。
        let answer = Task { [consent = app.consent] in
            try await Task.sleep(for: .seconds(4))
            try Data().write(to: consent)
        }
        defer { answer.cancel() }

        let elapsed = await ContinuousClock().measure { await app.item.quit() }

        #expect(files.fileExists(atPath: app.asked.fileSystemPath))
        #expect(elapsed >= .seconds(4))
        #expect(elapsed < .seconds(14))
        try app.vault.restore(app.item)
        #expect(try contents(of: app.original) == app.contents)
        #expect(!files.fileExists(atPath: app.item.url.fileSystemPath))
        #expect(try app.vault.hidden().isEmpty)
    }

    private func openStubbornApp() async throws -> StubbornApp {
        // 测试进程里 NSApp 默认是 nil，`quit()` 会用到。
        await MainActor.run { _ = NSApplication.shared }
        // `runningApplications` 给出的路径不带 /private，临时目录里的 App 会对不上，所以放在构建目录里。
        let folder = URL(filePath: #filePath, directoryHint: .notDirectory)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: ".build/quitting-\(UUID().uuidString)", directoryHint: .isDirectory)
        try files.createDirectory(at: folder.appending(path: "Library"), withIntermediateDirectories: true)
        let vault = Vault(
            store: folder.appending(path: "Library/store", directoryHint: .isDirectory),
            launchdDirectories: [], desktop: desktop.desktop)
        let original = folder.appending(path: "Stubborn.app", directoryHint: .isDirectory)
        let asked = folder.appending(path: "asked")
        let consent = folder.appending(path: "consent")
        let ready = folder.appending(path: "ready")
        // on quit 里不调用 continue quit 就是拒绝退出。
        let source = """
            on run
                do shell script "/usr/bin/touch " & quoted form of "\(ready.fileSystemPath)"
            end run
            on quit
                do shell script "/usr/bin/touch " & quoted form of "\(asked.fileSystemPath)"
                try
                    do shell script "/bin/test -e " & quoted form of "\(consent.fileSystemPath)"
                    continue quit
                end try
            end quit
            on idle
                try
                    do shell script "/bin/test -e " & quoted form of "\(consent.fileSystemPath)"
                    do shell script "/bin/test -e " & quoted form of "\(asked.fileSystemPath)"
                    quit
                end try
                return 1
            end idle
            """
        let script = folder.appending(path: "stubborn.applescript")
        try source.write(to: script, atomically: true, encoding: .utf8)
        try run("/usr/bin/osacompile", "-s", "-o", original.fileSystemPath, script.fileSystemPath)
        let plist = original.appending(path: "Contents/Info.plist").fileSystemPath
        // 只在后台运行，`quit()` 里的激活不会抢走焦点。必须在启动前写好。
        try run("/usr/bin/plutil", "-replace", "LSBackgroundOnly", "-bool", "true", plist)
        try run("/usr/bin/plutil", "-replace", "CFBundleIdentifier", "-string", "app.eclipse.tests.stubborn", plist)
        try run("/usr/bin/codesign", "-f", "-s", "-", original.fileSystemPath)
        let before = try contents(of: original)

        try vault.hide(original)
        let bundle = try vault.unseal(#require(try vault.hidden().first))
        let item = try #require(try vault.hidden().first)

        let process = Process()
        // 不经过 NSWorkspace.openApplication，少在系统里留登记。
        process.executableURL = bundle.appending(path: "Contents/MacOS/applet")
        try process.run()
        let app = StubbornApp(
            folder: folder, vault: vault, process: process, item: item, original: original, asked: asked,
            consent: consent, contents: before)
        do {
            var instance: NSRunningApplication?
            let deadline = ContinuousClock.now + .seconds(20)
            while ContinuousClock.now < deadline {
                // `runningApplications` 靠主 run loop 刷新。测试进程里只挂起等待时，它可能一直是旧的。
                await MainActor.run { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1)) }
                instance = NSWorkspace.shared.runningApplications.first {
                    $0.processIdentifier == process.processIdentifier
                }
                if instance?.isFinishedLaunching == true, files.fileExists(atPath: ready.fileSystemPath) { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            #expect(files.fileExists(atPath: ready.fileSystemPath))
            // `quit()` 按这个路径认 App，对不上时请求根本发不出去。
            #expect(try #require(instance?.bundleURL).fileSystemPath == item.url.fileSystemPath)
        } catch {
            app.stop()
            throw error
        }
        return app
    }

    /// 生成和签名决定内容的几个文件。
    private func contents(of app: URL) throws -> [Data] {
        try ["Info.plist", "Resources/Scripts/main.scpt", "_CodeSignature/CodeResources", "MacOS/applet"].map {
            try Data(contentsOf: app.appending(path: "Contents/\($0)"))
        }
    }

    private func run(_ executable: String, _ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }
}

private struct StubbornApp {
    let folder: URL
    let vault: Vault
    let process: Process
    let item: HiddenItem
    let original: URL
    /// App 收到「请退出」时创建。
    let asked: URL
    /// 存在时 App 才肯退出。
    let consent: URL
    let contents: [Data]

    /// 读取图标和启动 App 时，系统会自动登记它，所以要注销。
    func stop() {
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        process.waitUntilExit()
        let unregister = Process()
        unregister.executableURL = URL(
            filePath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework"
                + "/Support/lsregister")
        unregister.arguments = ["-u", original.fileSystemPath, item.url.fileSystemPath]
        unregister.standardOutput = FileHandle.nullDevice
        unregister.standardError = FileHandle.nullDevice
        if (try? unregister.run()) != nil { unregister.waitUntilExit() }
        try? FileManager.default.removeItem(at: folder)
    }
}
