/// 隐藏和移出时只分两类，文件夹和文件的处理相同。两类对应的系统设置都写在这里。
enum Category {
    case app, document

    var permission: VaultError.Permission { self == .app ? .appManagement : .filesAndFolders }
    var dockSection: Desktop.DockSection { self == .app ? .apps : .documents }
    /// 里面有程序在运行时报告的错误。
    var busyError: VaultError { self == .app ? .running : .inUse }
}

extension VisibleItem {
    var category: Category { kind == .app ? .app : .document }
}

extension HiddenItem {
    var category: Category { form == .document ? .document : .app }
}
