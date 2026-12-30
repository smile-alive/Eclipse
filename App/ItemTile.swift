import SwiftUI

struct ItemTile: View {
    let name: String
    let icon: NSImage?
    let size: IconSize
    let isRunning: Bool
    let isPending: Bool
    let isSelected: Bool
    /// 移出时会退出正在运行的 App，可能是同时选中的另一个。
    let removalQuitsApp: Bool
    /// 参数表示按住了 Cmd：加选或取消这一个，不影响其他选中项。
    let select: (Bool) -> Void
    let open: () -> Void
    let remove: () -> Void

    /// 给两行名字和运行标记留出位置，每一行图标才对得齐。
    static func height(_ size: IconSize) -> CGFloat { size.side + 62 }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var isWindowActive

    var body: some View {
        Button(action: click) {
            VStack(spacing: 4) {
                Image(nsImage: icon ?? NSImage())
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.side, height: size.side)
                    .phaseAnimator(isPending && !reduceMotion ? [1, 0.55] : [isPending ? 0.55 : 1]) { icon, opacity in
                        icon.opacity(opacity).scaleEffect(opacity < 1 && !reduceMotion ? 0.95 : 1)
                    } animation: { _ in
                        .easeInOut(duration: 0.5)
                    }
                    .padding(TileButtonStyle.margin)
                Text(name)
                    .font(.callout.weight(.medium))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(
                        isSelected && isWindowActive ? Color(nsColor: .alternateSelectedControlTextColor) : .primary
                    )
                    .textRenderer(NameHighlight(color: highlight))
                    .padding(.horizontal, 5)
                Circle()
                    .fill(.green)
                    .frame(width: 6, height: 6)
                    .scaleEffect(isRunning ? 1 : 0)
                    .animation(.spring(duration: 0.35, bounce: reduceMotion ? 0 : 0.5), value: isRunning)
            }
            .frame(height: Self.height(size), alignment: .top)
        }
        .buttonStyle(TileButtonStyle(size: size, isSelected: isSelected))
        // 键盘焦点归整个网格，由方向键移动选中项。
        .focusable(false)
        .contextMenu {
            Button("Open", action: open)
            Button(.remove(quittingApp: removalQuitsApp), action: remove)
        }
        .disabled(isPending)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityValue(status)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// 和访达一样，选中时文件名的底色是强调色，窗口不在前面时变灰。
    private var highlight: Color {
        guard isSelected else { return .clear }
        return Color(
            nsColor: isWindowActive ? .selectedContentBackgroundColor : .unemphasizedSelectedContentBackgroundColor)
    }

    private var status: Text { isPending ? Text("Busy") : isRunning ? Text("Running") : Text(verbatim: "") }

    /// 和访达一样，单击选中，按住 Cmd 单击多选，双击打开。
    private func click() {
        let event = NSApp.currentEvent
        let isAdding = event?.modifierFlags.contains(.command) == true
        if event?.type == .leftMouseUp, isAdding || event?.clickCount == 1 {
            select(isAdding)
        } else {
            open()
        }
    }
}
