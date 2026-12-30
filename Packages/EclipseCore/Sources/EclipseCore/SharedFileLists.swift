import Foundation

/// 苹果菜单「最近使用的项目」和访达侧边栏的「个人收藏」。
///
/// 系统没有提供替代接口，LSSharedFileList 是唯一能只改一条、保留其余的办法。
/// 接口不在了或读不到列表时什么也不做，隐藏、打开和移出照常进行。
struct SharedFileLists {
    let api: SharedFileListAPI?

    func removeFromRecents(_ urls: [URL]) {
        guard let api else { return }
        remove(urls, from: api.recentApps)
        remove(urls, from: api.recentDocuments)
    }

    func sidebarIndex(of url: URL) -> Int? {
        guard let api else { return nil }
        return read(api.sidebarFavorites)?.items.firstIndex { path(of: $0) == url.fileSystemPath }
    }

    func removeFromSidebar(_ urls: [URL]) {
        guard let api else { return }
        remove(urls, from: api.sidebarFavorites)
    }

    func addToSidebar(_ url: URL, at index: Int) {
        guard let api, let (list, items) = read(api.sidebarFavorites) else { return }
        withExtendedLifetime(items) {
            let previous =
                index == 0 || items.isEmpty
                ? api.beforeFirst
                : UnsafeRawPointer(Unmanaged.passUnretained(items[min(index, items.count) - 1]).toOpaque())
            api.insert(list, previous, nil, nil, url as CFURL, nil, nil)?.release()
        }
    }

    private func remove(_ urls: [URL], from kind: CFString) {
        guard !urls.isEmpty, let api, let (list, items) = read(kind) else { return }
        let paths = Set(urls.map(\.fileSystemPath))
        for item in items where path(of: item).map(paths.contains) == true { _ = api.remove(list, item) }
    }

    private func read(_ kind: CFString) -> (list: CFTypeRef, items: [CFTypeRef])? {
        guard let api, let list = api.create(nil, kind, nil)?.takeRetainedValue() else { return nil }
        let items = api.copySnapshot(list, nil)?.takeRetainedValue() as? [CFTypeRef]
        return (list, items ?? [])
    }

    private func path(of item: CFTypeRef) -> String? {
        // 解析时不弹窗询问（1），也不挂载磁盘（2）。
        (api?.copyResolvedURL(item, 1 | 2, nil)?.takeRetainedValue() as URL?)?.fileSystemPath
    }
}
