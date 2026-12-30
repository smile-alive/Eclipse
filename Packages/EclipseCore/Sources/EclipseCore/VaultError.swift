/// 不能隐藏或移出的原因。给用户看的文字由界面层决定。
public enum VaultError: Error, Equatable {
    /// 不存在、是符号链接，或者在 App 包里面。
    case unsupported
    case running
    /// 文件夹里有程序正在运行。
    case inUse
    case blocked(Obstacle)
    /// 原来的位置已有同名的东西。
    case nameTaken
    /// 原来所在的文件夹不在了，附带它的路径。
    case folderMissing(String)
    case notPermitted(Permission)
    /// 附带系统给出的原因。
    case moveFailed(String)
    /// 本体已经移好，但 Dock 或系统登记没有更新成功，附带原因。
    case desktopNotUpdated(String)

    /// 「隐私与安全性」里需要打开的权限。
    public enum Permission: Sendable {
        case appManagement, filesAndFolders
    }
}
