import Foundation

/// 运行时才去系统里找的 LSSharedFileList 接口。
///
/// 这套接口早已弃用，又没有替代。直接链接的话，系统哪天移除它，Eclipse 会在启动时就崩溃。
/// 这样写，少了任何一个接口都只会得到 nil，由调用的地方跳过。
///
/// 里面只有函数地址和系统常量，不会改变，可以跨线程用。
struct SharedFileListAPI: @unchecked Sendable {
    typealias Create = @convention(c) (CFAllocator?, CFString, CFTypeRef?) -> Unmanaged<CFTypeRef>?
    typealias CopySnapshot = @convention(c) (CFTypeRef, UnsafeMutablePointer<UInt32>?) -> Unmanaged<CFArray>?
    typealias CopyURL = @convention(c) (CFTypeRef, UInt32, UnsafeMutableRawPointer?) -> Unmanaged<CFURL>?
    typealias Remove = @convention(c) (CFTypeRef, CFTypeRef) -> OSStatus
    typealias Insert =
        @convention(c) (CFTypeRef, UnsafeRawPointer, CFString?, OpaquePointer?, CFURL, CFDictionary?, CFArray?) ->
        Unmanaged<CFTypeRef>?

    let create: Create
    let copySnapshot: CopySnapshot
    let copyResolvedURL: CopyURL
    let remove: Remove
    let insert: Insert
    let recentApps: CFString
    let recentDocuments: CFString
    let sidebarFavorites: CFString
    /// 表示「插到最前面」的特殊值，不是真正的对象，当成对象引用会崩溃。
    let beforeFirst: UnsafeRawPointer

    static let system = SharedFileListAPI(
        framework: "/System/Library/Frameworks/CoreServices.framework/CoreServices")

    init?(framework: String) {
        guard let library = dlopen(framework, RTLD_LAZY) else { return nil }
        func function<T>(_ name: String, as type: T.Type) -> T? {
            dlsym(library, "LSSharedFileList" + name).map { unsafeBitCast($0, to: type) }
        }
        func constant(_ name: String) -> UnsafeRawPointer? {
            dlsym(library, "kLSSharedFileList" + name)?.load(as: UnsafeRawPointer?.self)
        }
        func listType(_ name: String) -> CFString? {
            constant(name).map { Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() }
        }
        guard let create = function("Create", as: Create.self),
            let copySnapshot = function("CopySnapshot", as: CopySnapshot.self),
            let copyResolvedURL = function("ItemCopyResolvedURL", as: CopyURL.self),
            let remove = function("ItemRemove", as: Remove.self),
            let insert = function("InsertItemURL", as: Insert.self),
            let recentApps = listType("RecentApplicationItems"),
            let recentDocuments = listType("RecentDocumentItems"),
            let sidebarFavorites = listType("FavoriteItems"),
            let beforeFirst = constant("ItemBeforeFirst")
        else { return nil }
        self.create = create
        self.copySnapshot = copySnapshot
        self.copyResolvedURL = copyResolvedURL
        self.remove = remove
        self.insert = insert
        self.recentApps = recentApps
        self.recentDocuments = recentDocuments
        self.sidebarFavorites = sidebarFavorites
        self.beforeFirst = beforeFirst
    }
}
