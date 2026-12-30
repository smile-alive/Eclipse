import AppKit
import EclipseCore
import QuickLookThumbnailing

/// 网格里显示的图标。App 用隐藏前存下的图标，文件和访达一样显示缩略图。
struct ItemIcon {
    let image: NSImage
    /// 生成缩略图时文件的修改时间。还没有缩略图时为 nil。
    private let modified: Date?

    /// 马上能显示的图标。文件先用所属类型的图标，缩略图由 `refreshed(for:)` 生成。
    init(_ item: HiddenItem) {
        let stored = item.isApp ? NSImage(contentsOf: item.appIcon) : nil
        self.init(image: stored ?? NSWorkspace.shared.icon(forFile: item.url.fileSystemPath), modified: nil)
    }

    private init(image: NSImage, modified: Date?) {
        self.image = image
        self.modified = modified
    }

    /// 文件还没有缩略图，或者生成后又改过时，返回新的。
    func refreshed(for item: HiddenItem) async -> ItemIcon? {
        guard !item.isApp,
            let date = try? FileManager.default.attributesOfItem(atPath: item.url.fileSystemPath)[.modificationDate]
                as? Date,
            date != modified
        else { return nil }
        // 按最大一档生成，放大时不用重新做。
        let side = IconSize.huge.side
        let request = QLThumbnailGenerator.Request(
            fileAt: item.url, size: CGSize(width: side, height: side), scale: 2, representationTypes: .all)
        request.iconMode = true
        let thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
        return ItemIcon(image: thumbnail?.nsImage ?? image, modified: date)
    }
}
