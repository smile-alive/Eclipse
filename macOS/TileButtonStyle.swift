import SwiftUI

/// 灰底只衬在图标后面。悬停时浅一些，和访达一样，按下立即显示选中的灰底，图标不动。
struct TileButtonStyle: ButtonStyle {
    let size: IconSize
    var isSelected = false

    /// 灰底比图标每边多出的宽度。
    static let margin: CGFloat = 6

    func makeBody(configuration: Configuration) -> some View {
        Tile(label: configuration.label, size: size, isPressed: configuration.isPressed, isSelected: isSelected)
    }

    /// 每个按钮各自记录悬停状态。
    private struct Tile<Label: View>: View {
        let label: Label
        let size: IconSize
        let isPressed: Bool
        let isSelected: Bool

        @State private var isHovering = false

        var body: some View {
            label
                .background(alignment: .top) {
                    RoundedRectangle(cornerRadius: size.side / 8)
                        .fill(.primary.opacity(isPressed || isSelected ? 0.12 : isHovering ? 0.05 : 0))
                        .frame(width: size.side + 2 * margin, height: size.side + 2 * margin)
                }
                .contentShape(.rect)
                .onHover { isHovering = $0 }
                .animation(.easeOut(duration: 0.15), value: isHovering)
        }
    }
}
