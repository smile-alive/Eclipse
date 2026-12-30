import EclipseCore
import Foundation

struct Failure {
    let title: String
    let reason: String
    var permission: VaultError.Permission?
}

extension Failure {
    init(_ title: String, _ error: any Error) {
        self.init(
            title: Self.isMoved(error) ? Self.dockTitle : title, reason: Self.reason(for: error),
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

    /// 一次处理多个时，把出错的合并成一条。
    init?(_ operation: Operation, _ failures: [(name: String, error: any Error)]) {
        guard let first = failures.first else { return nil }
        let unmoved = failures.filter { !Self.isMoved($0.error) }
        let title =
            switch unmoved.count {
            case 0: Self.dockTitle
            case 1: operation.title(for: unmoved[0].name)
            default: operation.title(for: unmoved.count)
            }
        // 提醒框放不下太多行。
        let shown = failures.count > 6 ? 5 : failures.count
        var lines = failures.prefix(shown).map {
            String(localized: "\($0.name): \(Self.reason(for: $0.error))")
        }
        if failures.count > shown { lines.append(String(localized: "And \(failures.count - shown) more.")) }
        self.init(
            title: title,
            reason: failures.count == 1 ? Self.reason(for: first.error) : lines.joined(separator: "\n"),
            permission: failures.lazy.compactMap { Self.permission(for: $0.error) }.first)
    }

    init?(unreadable folders: [URL]) {
        guard !folders.isEmpty else { return nil }
        let paths = folders.map { ($0.fileSystemPath as NSString).abbreviatingWithTildeInPath }.joined(separator: "\n")
        self.init(
            title: String(localized: "Can’t Read Hidden Items"),
            reason: String(localized: "Their records are damaged. The items are still in:\n\(paths)"))
    }

    private static var dockTitle: String { String(localized: "Can’t Update the Dock") }

    /// 本体已经移好，不能再说「无法添加」或「无法移出」。
    private static func isMoved(_ error: any Error) -> Bool {
        error as? VaultError == .desktopNotUpdated
    }

    private static func reason(for error: any Error) -> String {
        (error as? VaultError)?.reason ?? error.localizedDescription
    }

    private static func permission(for error: any Error) -> VaultError.Permission? {
        guard case .notPermitted(let permission) = error as? VaultError else { return nil }
        return permission
    }
}
