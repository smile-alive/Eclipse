import SwiftUI

/// 从空白处拖出一个框，选中框碰到的项目，和访达一样。拖到上下边缘以外时自动滚动。
struct MarqueeSelection<ID: Hashable>: ViewModifier {
    @Binding var selection: Set<ID>
    @Binding var scroll: ScrollPosition
    /// 内容坐标里，这个范围碰到的项目。
    let items: (CGRect) -> Set<ID>

    private struct Drag {
        /// 起点跟着内容滚动，所以记内容坐标；指针在窗口里不动，所以记窗口坐标。
        let start: CGPoint
        var pointer: CGPoint
        /// 按住 Cmd 开始拖时保留原来的选中项，框到的反选。
        let kept: Set<ID>
    }

    // 拖动被系统中断时会自动清空，不会留下一个框。
    @GestureState private var drag: Drag?
    @State private var geometry = ScrollGeometry(
        contentOffset: .zero, contentSize: .zero, contentInsets: EdgeInsets(), containerSize: .zero)

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: ScrollGeometry.self, of: \.self) { geometry = $1 }
            .gesture(
                DragGesture(minimumDistance: 3).updating($drag) { value, drag, _ in
                    if drag != nil {
                        drag?.pointer = value.location
                        return
                    }
                    let start = inContent(value.startLocation)
                    guard items(CGRect(origin: start, size: CGSize(width: 1, height: 1))).isEmpty else { return }
                    let isAdding = NSApp.currentEvent?.modifierFlags.contains(.command) == true
                    drag = Drag(start: start, pointer: value.location, kept: isAdding ? selection : [])
                }
            )
            .overlay(alignment: .topLeading) {
                if let frame {
                    Rectangle()
                        .fill(.primary.opacity(0.1))
                        .strokeBorder(.primary.opacity(0.3))
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY - top)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .clipped()
            .onChange(of: frame) {
                guard let frame, let drag else { return }
                let selected = drag.kept.symmetricDifference(items(frame))
                if selected != selection { selection = selected }
            }
            .task(id: step) {
                while step != 0, !Task.isCancelled {
                    let bottom = geometry.contentSize.height - height
                    scroll.scrollTo(y: min(max(top + step, 0), max(bottom, 0)))
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
    }

    private var frame: CGRect? {
        guard let drag else { return nil }
        let end = inContent(drag.pointer)
        return CGRect(
            x: min(drag.start.x, end.x), y: min(drag.start.y, end.y), width: abs(end.x - drag.start.x),
            height: abs(end.y - drag.start.y))
    }

    /// 每次自动滚动多少，离边缘越远越快。
    private var step: CGFloat {
        guard let y = drag?.pointer.y else { return 0 }
        let distance = y < 0 ? y : max(y - height, 0)
        return min(max((distance / 4).rounded(.awayFromZero), -20), 20)
    }

    /// 工具栏下面能看到的第一行内容。
    private var top: CGFloat { geometry.contentOffset.y + geometry.contentInsets.top }
    private var height: CGFloat {
        geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
    }

    private func inContent(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x, y: point.y + top) }
}
