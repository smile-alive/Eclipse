import EclipseCore
import Foundation

struct Failure {
    let title: String
    let reason: String
    var permission: VaultError.Permission?
}

extension Failure {
    init(_ title: String, _ error: any Error) {
        // 本体已经移好，不能再说「无法添加」或「无法移出」。
        let isMoved = if case .desktopNotUpdated = error as? VaultError { true } else { false }
        self.init(
            title: isMoved ? String(localized: "Can’t Update the Dock") : title, reason: Self.reason(for: error),
            permission: Self.permission(for: error))
    }

    enum Operation {
        case add, open, remove

        fileprivate func title(for name: String) -> String {
            switch self {
            case .add: String(localized: "Can’t Add “\(name)”")
            case .open: String(localized: "Can’t Open “\(name)”")
            case .remove: String(localized: "Can’t Remove “\(name)”")
            }
        }

        fileprivate func title(for count: Int) -> String {
            switch self {
            case .add: String(localized: "Can’t Add \(count) Items")
            case .open: String(localized: "Can’t Open \(count) Items")
            case .remove: String(localized: "Can’t Remove \(count) Items")
            }
        }
    }

    /// 一次处理多个时，把没做成的合并成一条。
    init?(_ operation: Operation, _ failures: [(name: String, error: any Error)]) {
        guard let first = failures.first else { return nil }
        guard failures.count > 1 else {
            self.init(operation.title(for: first.name), first.error)
            return
        }
        // 提醒框放不下太多行。
        let shown = failures.count > 6 ? 5 : failures.count
        var lines = failures.prefix(shown).map {
            String(localized: "\($0.name): \(Self.reason(for: $0.error))")
        }
        if failures.count > shown { lines.append(String(localized: "And \(failures.count - shown) more.")) }
        self.init(
            title: operation.title(for: failures.count), reason: lines.joined(separator: "\n"),
            permission: failures.lazy.compactMap { Self.permission(for: $0.error) }.first)
    }

    init?(unreadable folders: [URL]) {
        guard !folders.isEmpty else { return nil }
        let paths = folders.map { ($0.fileSystemPath as NSString).abbreviatingWithTildeInPath }.joined(separator: "\n")
        self.init(
            title: String(localized: "Can’t Read Hidden Items"),
            reason: String(localized: "Their records are damaged. The items are still in:\n\(paths)"))
    }

    private static func reason(for error: any Error) -> String {
        (error as? VaultError)?.reason ?? error.localizedDescription
    }

    private static func permission(for error: any Error) -> VaultError.Permission? {
        guard case .notPermitted(let permission) = error as? VaultError else { return nil }
        return permission
    }
}
