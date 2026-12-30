import Foundation

/// 把藏好的 App 内容原样移进一个新建的外层文件夹。
///
/// Spotlight 索引和「最近使用的 App」按文件编号追踪 App，移动和改名都甩不掉；索引停止更新时，
/// 旧条目会一直带着原名出现在搜索里。外层文件夹换新后，那些记录就没有对象可指。
enum OuterFolder {
    /// 每一步都只是改名，中断后再调用一次会从断点继续。
    static func renew(in folder: URL) throws {
        let files = FileManager.default
        let sealed = HiddenItem.sealedBundle(in: folder)
        let fresh = HiddenItem.freshBundle(in: folder)
        if files.fileExists(atPath: sealed.fileSystemPath) {
            let dates = try files.attributesOfItem(atPath: sealed.fileSystemPath)
                .filter { [.creationDate, .modificationDate].contains($0.key) }
            if !files.fileExists(atPath: fresh.fileSystemPath) {
                try files.createDirectory(at: fresh, withIntermediateDirectories: false)
            }
            // 上次可能刚建好就中断了，所以旧外层还在就再抄一遍属性。
            guard copyfile(sealed.fileSystemPath, fresh.fileSystemPath, nil, copyfile_flags_t(COPYFILE_METADATA)) == 0
            else { throw VaultError.lastSystemError }
            try copyQuarantine(from: sealed, to: fresh)
            for name in try files.contentsOfDirectory(atPath: sealed.fileSystemPath) {
                try Rename.move(
                    sealed.appending(path: name), to: fresh.appending(path: name), permission: .appManagement)
            }
            try files.setAttributes(dates, ofItemAtPath: fresh.fileSystemPath)
            // rmdir 只删得掉空文件夹。
            guard rmdir(sealed.fileSystemPath) == 0 else { throw VaultError.lastSystemError }
        }
        try Rename.move(fresh, to: sealed, permission: .appManagement)
    }

    /// 里面的内容不能全部移走时抛出原因，否则会卡在一半。锁定的东西移不动，改变一个文件夹的上级还需要它本身可写。
    /// 可写只认 EACCES：EPERM 是缺「App 管理」权限，留给移动时报告，系统那时才会询问用户。
    static func checkRenewable(_ app: URL) throws {
        let contents = try FileManager.default.contentsOfDirectory(
            at: app, includingPropertiesForKeys: [.isDirectoryKey])
        for url in contents {
            if Obstacle.isLocked(url.fileSystemPath) { throw VaultError.blocked(.locked) }
            let isDirectory = try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
            if isDirectory, access(url.fileSystemPath, W_OK) != 0, errno == EACCES {
                throw VaultError.blocked(.needsAdministrator)
            }
        }
    }

    static func finishInterruptedRenewal(in folder: URL) throws {
        if FileManager.default.fileExists(atPath: HiddenItem.freshBundle(in: folder).fileSystemPath) {
            try renew(in: folder)
        }
    }

    /// copyfile 会改写下载来源标记，丢掉「用户已允许打开」，系统就会再问一次。所以按原样写回。
    private static func copyQuarantine(from source: URL, to destination: URL) throws {
        let name = "com.apple.quarantine"
        let size = getxattr(source.fileSystemPath, name, nil, 0, 0, 0)
        guard size > 0 else { return }
        var value = [UInt8](repeating: 0, count: size)
        guard getxattr(source.fileSystemPath, name, &value, size, 0, 0) == size,
            setxattr(destination.fileSystemPath, name, value, size, 0, 0) == 0
        else { throw VaultError.lastSystemError }
    }
}
