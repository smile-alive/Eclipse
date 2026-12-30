import Foundation

enum Rename {
    /// `permission` 是系统拒绝时要提示用户打开的权限。
    static func move(_ source: URL, to destination: URL, permission: VaultError.Permission) throws {
        try move(source, toPath: destination.fileSystemPath, permission: permission)
    }

    static func move(_ source: URL, toPath destination: String, permission: VaultError.Permission) throws {
        // RENAME_EXCL 保证不覆盖。不用 FileManager.moveItem，它跨卷时会复制再删除。
        guard renamex_np(source.fileSystemPath, destination, UInt32(RENAME_EXCL)) != 0 else { return }
        // 后面的调用会改掉 errno，先存下来。
        let code = errno
        let folder = URL(filePath: destination).deletingLastPathComponent().fileSystemPath
        switch code {
        case EEXIST: throw VaultError.nameTaken
        case ENOENT where !FileManager.default.fileExists(atPath: folder): throw VaultError.folderMissing(folder)
        case EPERM, EACCES: throw VaultError.notPermitted(permission)
        default: throw VaultError.system(code)
        }
    }
}

extension VaultError {
    static var lastSystemError: VaultError { system(errno) }

    fileprivate static func system(_ code: Int32) -> VaultError {
        .moveFailed(NSError(domain: NSPOSIXErrorDomain, code: Int(code)).localizedDescription)
    }
}
