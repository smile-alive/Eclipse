import EclipseCore
import QuickLook
import SwiftUI

/// 隐藏的项目。键盘操作和访达一致：方向键移动选中项，Esc 取消选中。
///
/// 打开和移出的快捷键在主菜单里，回车是列表里额外的打开方式。
struct ItemGrid: View {
    @Bindable var library: Library
    let isDropping: Bool

    @AppStorage(IconSize.key) private var size = IconSize.medium
    @State private var scroll = ScrollPosition()
    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 随窗口变化，一直显示滚动条时不含滚动条。
    @State private var width: CGFloat = 0

    private static let margin = CGSize(width: 8, height: 14)
    private static let rowSpacing: CGFloat = 6

    private var layout: TileLayout {
        let side = size.side + 2 * TileButtonStyle.margin
        return TileLayout(
            width: width,
            // 名字比图标宽，每格要多留一些。最小的图标也要放得下 IMG_1234.PNG 这样的名字。
            minimumCellWidth: max(size.side + 40, 100), rowHeight: ItemTile.height(size) + Self.rowSpacing,
            margin: Self.margin,
            // 图标和第一行名字。
            target: CGSize(width: side, height: side + 20))
    }

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: layout.columns),
                spacing: Self.rowSpacing
            ) {
                ForEach(library.items) { item in
                    ItemTile(
                        name: item.name, icon: library.icons[item.id]?.image, size: size,
                        isRunning: library.running.contains(item.id),
                        isPending: library.pending.contains(item.id), isSelected: library.selection.contains(item.id),
                        removalQuitsApp: library.isAnyRunning(targets(of: item))
                    ) { isAdding in
                        library.selection.press(item.id, isAdding: isAdding)
                    } release: {
                        library.selection.release(item.id)
                    } doubleClick: {
                        library.selection.doubleClick(item.id)
                    } secondaryClick: {
                        library.selection.secondaryClick(item.id)
                    } open: {
                        Task { await library.open(targets(of: item)) }
                    } remove: {
                        Task { await library.remove(targets(of: item)) }
                    }
                    // VoiceOver 一次只读一个图标，所以只处理这一个，不管还选中了哪些。
                    .accessibilityAction { Task { await library.open([item]) } }
                    .accessibilityAction(named: .remove(quittingApp: library.isAnyRunning([item]))) {
                        Task { await library.remove([item]) }
                    }
                    .accessibilityAction(named: library.selection.contains(item.id) ? "Deselect" : "Select") {
                        library.selection.click(item.id, isAdding: true)
                    }
                    .transition(ZoomTransition(start: 0.5, end: 1.25, reduceMotion: reduceMotion))
                }
                if !library.items.isEmpty {
                    AddTile(size: size) { library.isPicking = true }
                        .opacity(isDropping ? 0 : 1)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .scrollTargetLayout()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .padding(.vertical, Self.margin.height)
            .padding(.horizontal, Self.margin.width)
            .animation(reduceMotion ? nil : .spring(duration: 0.3), value: size)
        }
        .contentShape(.rect)
        .onTapGesture {
            // 按住 Cmd 加选时可能点偏，不清空已经选好的。
            guard NSApp.currentEvent?.modifierFlags.contains(.command) != true else { return }
            library.selection.ids = []
        }
        .modifier(
            MarqueeSelection(selection: $library.selection.ids, scroll: $scroll) { area in
                Set(layout.indices(in: area, count: library.items.count).map { library.items[$0].id })
            }
        )
        .scrollPosition($scroll)
        .onChange(of: library.items.count) { old, new in
            // 新添加的排在最后，内容多时滚过去才看得到。
            if new > old { withAnimation(reduceMotion ? nil : .default) { scroll.scrollTo(edge: .bottom) } }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onMoveCommand(perform: move)
        .onKeyPress(.return, phases: .down) { _ in
            guard !library.selection.isEmpty else { return .ignored }
            Task { await library.open(library.selectedItems) }
            return .handled
        }
        .onKeyPress(.space, phases: .down) { _ in
            guard let file = library.selectedItems.first(where: { !$0.isApp }) else { return .ignored }
            library.previewed = file.url
            return .handled
        }
        .quickLookPreview($library.previewed, in: previewable)
        .onChange(of: library.previewed, followPreview)
        .onExitCommand { library.selection.ids = [] }
        .onCommand(#selector(NSResponder.selectAll)) { library.selection.ids = Set(library.items.map(\.id)) }
    }

    private func targets(of item: HiddenItem) -> [HiddenItem] {
        library.selection.targets(of: item, in: library.items)
    }

    /// 预览里能用方向键翻看的文件：选中多个时只看这些，否则看全部。藏好的 App 只会显示成一个普通文件夹，所以不预览。
    private var previewable: [URL] {
        (library.selection.ids.count > 1 ? library.selectedItems : library.items).filter { !$0.isApp }.map(\.url)
    }

    private func followPreview() {
        guard library.selection.ids.count <= 1,
            let item = library.items.first(where: { $0.url == library.previewed })
        else { return }
        library.selection.ids = [item.id]
        scroll.scrollTo(id: item.id)
    }

    private func move(_ direction: MoveCommandDirection) {
        let offset =
            switch direction {
            case .left: -1
            case .right: 1
            case .up: -layout.columns
            case .down: layout.columns
            @unknown default: 0
            }
        library.selection.move(by: offset, in: library.items.map(\.id))
        if let selection = library.selection.ids.first { scroll.scrollTo(id: selection) }
    }
}
