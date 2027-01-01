import AppKit
import EclipseCore

/// 界面背后的状态。对磁盘的改动逐个执行，避免同一项同时被移动两次。
@Observable
final class Library {
    private(set) var isUnlocked = false {
        didSet { restartAutoLock() }
    }
    private(set) var items: [HiddenItem] = []
    private(set) var icons: [HiddenItem.ID: ItemIcon] = [:]
    private(set) var running: Set<HiddenItem.ID> = []
    /// 正在打开或移出的项目，这期间不接受对它的其他操作。
    private(set) var pending: Set<HiddenItem.ID> = []
    var selection = Selection<HiddenItem.ID>()
    var previewed: URL?
    /// 选取文件的面板在别的进程里，收不到它的操作，所以打开期间停表。
    var isPicking = false {
        didSet { restartAutoLock() }
    }
    var failure: Failure?
    var isInSettings = false

    @ObservationIgnored private let vault = Vault()
    @ObservationIgnored private var isBusy = false
    @ObservationIgnored private var unlocking: Task<Void, Never>?
    @ObservationIgnored private var sealing: Task<Void, Never>?
    @ObservationIgnored private var thumbnails: Task<Void, Never>?
    @ObservationIgnored private var latestLoad = 0
    @ObservationIgnored private var autoLock = AutoLock(at: .now)
    @ObservationIgnored private var autoLocking: Task<Void, Never>?

    var selectedItems: [HiddenItem] { items.filter { selection.contains($0.id) } }

    func isAnyRunning(_ items: [HiddenItem]) -> Bool { items.contains { running.contains($0.id) } }

    func unlock() {
        guard unlocking == nil else { return }
        unlocking = Task {
            do {
                if try await Authenticator.authenticate() {
                    // 先读完再切换，解锁后不会闪过旧内容。
                    try await load()
                    let unreadable = try await offMain { [vault] in try vault.unreadable() }
                    // 等待期间窗口可能已经关了，那样下次打开必须重新验证。
                    guard !Task.isCancelled else { return }
                    isUnlocked = true
                    report(Failure(unreadable: unreadable))
                }
            } catch {
                guard !Task.isCancelled else { return }
                failure = Failure(String(localized: "Can’t Unlock Eclipse"), error)
            }
            if !Task.isCancelled { unlocking = nil }
        }
    }

    func lock() {
        unlocking?.cancel()
        unlocking = nil
        isUnlocked = false
        isPicking = false
        selection.ids = []
        previewed = nil
        failure = nil
    }

    func noteUse() { autoLock.use(at: .now) }

    func scheduleAutoLock() {
        autoLocking?.cancel()
        guard isUnlocked, let remaining = autoLock.remaining(at: .now, limit: AutoLockDelay.current.limit) else {
            return
        }
        guard remaining > .zero else { return lock() }
        autoLocking = Task {
            try? await Task.sleep(for: remaining)
            if !Task.isCancelled { scheduleAutoLock() }
        }
    }

    private func restartAutoLock() {
        if isPicking { autoLock.pause() } else { autoLock.resume(at: .now) }
        scheduleAutoLock()
    }

    func refresh() async {
        guard isUnlocked else { return }
        do {
            try await load()
        } catch {
            report(Failure(String(localized: "Can’t Read Hidden Items"), error))
        }
    }

    /// 全都不能添加时返回原因。只要有一个能添加就返回 nil，其余的在添加时再说明。
    func refusal(of urls: [URL]) -> Failure? {
        // 读取失败时留给下面逐项检查，由它给出原因。
        let surroundings = try? vault.surroundings()
        var failures: [(String, any Error)] = []
        for url in urls {
            do {
                try vault.check(url, in: surroundings)
                return nil
            } catch {
                failures.append((url.displayName, error))
            }
        }
        return Failure(.add, failures)
    }

    func add(_ urls: [URL]) async {
        var failures: [(String, any Error)] = []
        for url in urls {
            if let error = await change({ try $0.hide(url) }) { failures.append((url.displayName, error)) }
        }
        report(Failure(.add, failures))
    }

    /// 移出。正在运行的 App 先请它退出，它不肯退出（例如有未保存的内容）就不移出。
    func remove(_ chosen: [HiddenItem]) async {
        let failures = await each(Vault.restorationOrder(chosen)) { library, item in
            await item.quit()
            return await library.change { try $0.restore(item) }
        }
        report(Failure(.remove, failures))
    }

    func open(_ chosen: [HiddenItem]) async {
        let failures = await each(chosen) { library, item in
            await library.change { try await $0.open(item) }
        }
        report(Failure(.open, failures))
        if chosen.contains(where: \.isApp) { sealWhenQuit() }
        let files = chosen.filter { !$0.isApp }
        guard !files.isEmpty else { return }
        // 打开文件的 App 加载完才会记到「最近使用」里。更晚的在下次读取列表时清。
        try? await Task.sleep(for: .seconds(3))
        try? await offMain { [vault] in vault.forgetRecents(files) }
    }

    /// 逐个处理，返回没做成的。已经在处理的跳过，其余的从一开始就都标成正在处理。
    private func each(
        _ chosen: [HiddenItem], _ work: (Library, HiddenItem) async -> (any Error)?
    ) async -> [(String, any Error)] {
        // 旁白等辅助功能触发的操作没有鼠标和键盘事件。
        noteUse()
        let accepted = chosen.filter { pending.insert($0.id).inserted }
        var failures: [(String, any Error)] = []
        for item in accepted {
            if let error = await work(self, item) { failures.append((item.name, error)) }
            pending.remove(item.id)
        }
        return failures
    }

    func sealWhenQuit() {
        guard sealing == nil else { return }
        sealing = Task {
            var idle = IdleApps()
            var failed: Set<HiddenItem.ID> = []
            while true {
                // 读取失败时稍后再试，不能当成没有打开的 App。
                let opened = try? vault.opened()
                if opened?.isEmpty == true { break }
                try? await Task.sleep(for: .seconds(3))
                guard let opened, let processes = try? await offMain({ RunningProcesses() }) else { continue }
                for app in idle.check(opened, processes) {
                    // 失败后每轮都会再试，但只提醒一次。锁定时看不到提醒，留到解锁后。
                    if let error = await change({ try $0.sealIfIdle(app) }), isUnlocked,
                        failed.insert(app.id).inserted
                    {
                        report(Failure(String(localized: "Can’t Hide “\(app.name)” Again"), error))
                    }
                }
            }
            sealing = nil
        }
    }

    /// Eclipse 退出后没有进程负责重新藏好，所以退出前等正在进行的改动做完，再把不在运行的 App 都藏好。
    func finishBeforeTerminating() async {
        // 系统可能一直在等用户确认能不能打开某个 App，不能陪着无限等。
        let deadline = ContinuousClock.now + .seconds(10)
        while isBusy, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(50)) }
        guard !isBusy else { return }
        // 之后的改动都不再开始。
        isBusy = true
        try? await offMain { [vault] in try vault.sealIdleApps() }
    }

    private func load() async throws {
        latestLoad += 1
        let number = latestLoad
        let (hidden, processes) = try await offMain { [vault] in
            let hidden = try vault.hidden()
            vault.forgetRecents(hidden)
            return (hidden, RunningProcesses())
        }
        // 已经开始了更新的读取，这次的结果过时了。
        guard number == latestLoad else { return }
        icons = Dictionary(uniqueKeysWithValues: hidden.map { ($0.id, icons[$0.id] ?? ItemIcon($0)) })
        items = hidden
        running = Set(hidden.filter { $0.isApp && processes.contains(inside: $0.url) }.map(\.id))
        selection.ids.formIntersection(hidden.map(\.id))
        if !hidden.contains(where: { $0.url == previewed }) { previewed = nil }
        loadThumbnails()
    }

    /// 缩略图可能很慢，单独生成，不耽误解锁和其他操作。
    private func loadThumbnails() {
        thumbnails?.cancel()
        thumbnails = Task {
            for item in items {
                guard let icon = await icons[item.id]?.refreshed(for: item) else { continue }
                guard !Task.isCancelled else { return }
                icons[item.id] = icon
            }
        }
    }

    private func change(_ work: @escaping @Sendable (Vault) async throws -> Void) async -> (any Error)? {
        while isBusy { try? await Task.sleep(for: .milliseconds(50)) }
        isBusy = true
        defer { isBusy = false }
        var failure: (any Error)?
        do {
            try await offMain { [vault] in try await work(vault) }
        } catch {
            failure = error
        }
        await refresh()
        return failure
    }

    func report(_ failure: Failure?) {
        // 锁定时不提醒，否则锁定页会露出隐藏项目的名字。
        if isUnlocked, let failure { self.failure = failure }
    }

    @concurrent
    private nonisolated func offMain<T: Sendable>(_ work: @Sendable () async throws -> T) async throws -> T {
        try await work()
    }
}

extension URL {
    fileprivate var displayName: String {
        pathExtension == "app" ? deletingPathExtension().lastPathComponent : lastPathComponent
    }
}
