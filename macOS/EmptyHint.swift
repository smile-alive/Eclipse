import SwiftUI
import UniformTypeIdentifiers

/// 什么都没隐藏时的虚线框。拖入时三个图标向两边散开。
struct EmptyHint: View {
    let isDropping: Bool
    let add: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 34) {
            ZStack {
                Image(nsImage: NSWorkspace.shared.icon(for: .folder))
                    .resizable()
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(isSpread ? -24 : -12))
                    .offset(x: isSpread ? -150 : -75, y: 12)
                LandscapeThumbnail()
                    .rotationEffect(.degrees(isSpread ? 24 : 12))
                    .offset(x: isSpread ? 150 : 75, y: 12)
                Image(nsImage: NSWorkspace.shared.icon(forFile: "/System/Applications/App Store.app"))
                    .resizable()
                    .frame(width: 116, height: 116)
                    .scaleEffect(isSpread ? 0.8 : 1)
            }
            .accessibilityHidden(true)
            Button("Add", systemImage: "plus", action: add)
                .labelStyle(.iconOnly)
                .font(.system(size: 18, weight: .medium))
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .controlSize(.extraLarge)
                .accessibilityHint("Hides apps, files, and folders")
        }
        .opacity(isDropping ? 0 : 1)
        .animation(.spring(duration: 0.35), value: isDropping)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // 与窗口圆角同心。顶部两角离窗口圆角太远，跟着底部取同样的值。
            ConcentricRectangle(corners: .concentric, isUniform: true)
                .fill(.primary.opacity(0.02))
                .stroke(.secondary, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .opacity(isDropping ? 0 : 1)
        }
        // 内圆角 = 窗口圆角 - 边距。窗口圆角约 16，边距再大内圆角就没了。
        .padding(8)
    }

    private var isSpread: Bool { isDropping && !reduceMotion }
}
