import Foundation
import Testing

@testable import EclipseCore

/// 只读取，不改动用户的「最近使用」和侧边栏。
struct SharedFileListTests {
    /// 系统移除这套旧接口后，全部操作都应该安静地跳过，不能崩溃。
    @Test func missingAPIIsSkipped() {
        let file = URL(filePath: "/tmp/note.txt")
        // 有这个库，但里面没有要找的接口。
        #expect(SharedFileListAPI(framework: "/usr/lib/libz.dylib") == nil)
        #expect(SharedFileListAPI(framework: "/nonexistent") == nil)

        let lists = SharedFileLists(api: nil)
        lists.removeFromRecents([file])
        lists.removeFromSidebar([file])
        lists.addToSidebar(file, at: 0)
        #expect(lists.sidebarIndex(of: file) == nil)
    }

    /// 失败说明当前系统已经没有这套接口了：隐藏仍然可用，但最近使用和侧边栏不会再清理。
    @Test func currentSystemStillHasTheAPI() throws {
        let api = try #require(SharedFileListAPI.system)
        #expect(SharedFileLists(api: api).sidebarIndex(of: URL(filePath: "/nonexistent")) == nil)
    }
}
