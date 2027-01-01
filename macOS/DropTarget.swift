import SwiftUI

/// 接收拖进窗口的 App、文件和文件夹。整个窗口都能放，不需要对准虚线框。
@Observable
final class DropTarget {
    enum Phase { case idle, accepted, refused }

    private(set) var phase = Phase.idle
    private(set) var location = CGPoint.zero
    /// 每次松手被拒绝时加一，触发晃动。
    private(set) var refusals = 0

    @ObservationIgnored private let library: Library
    @ObservationIgnored private var refusal: Failure?

    init(library: Library) {
        self.library = library
    }

    func update(_ session: DropSession) {
        location = session.location
        library.noteUse()
        switch session.phase {
        case .entering:
            let urls = draggedURLs
            // 网页链接等不是文件的东西，不理会。
            guard !urls.isEmpty else { return }
            refusal = library.refusal(of: urls)
            phase = refusal == nil ? .accepted : .refused
        case .exiting, .ended(.cancel): phase = .idle
        // 松手后由 `drop(_:)` 收尾。
        case .active, .ended, .dataTransferCompleted: break
        @unknown default: break
        }
    }

    /// 不用 .move：有些来源 App 收到「移动」后会自己删掉原文件。
    /// 不能添加的文件也不用 .forbidden：那样松手时收不到回调，没法说明原因。
    func configuration(for session: DropSession) -> DropConfiguration {
        DropConfiguration(operation: draggedURLs.isEmpty ? .forbidden : .copy)
    }

    func drop(_ urls: [URL]) {
        guard let refusal else {
            Task {
                await library.add(urls)
                // 添加完再撤掉高亮，否则空窗口的插图会先闪回来一下。
                phase = .idle
            }
            return
        }
        refusals += 1
        Task {
            // 晃完再弹出提醒。
            try? await Task.sleep(for: .milliseconds(400))
            phase = .idle
            library.report(refusal)
        }
    }

    /// 松手后才能从系统拿到路径，来不及在拖动时判断，所以直接读系统的拖放剪贴板。
    private var draggedURLs: [URL] {
        NSPasteboard(name: .drag)
            .readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }
}
