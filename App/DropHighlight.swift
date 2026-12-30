import SwiftUI

/// 拖动时覆盖窗口的提示：能放是蓝色，不能放是红色加禁止符号。
struct DropHighlight: View {
    let drop: DropTarget

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ConcentricRectangle(corners: .concentric, isUniform: true)
                .fill(color.opacity(0.09))
                .stroke(color, lineWidth: 3)
                .padding(8)
            if drop.phase == .refused {
                Image(systemName: "nosign")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(.red, in: .circle)
                    // 跟在光标右上方，不被拖着的图标挡住。
                    .position(x: drop.location.x + 40, y: drop.location.y - 40)
            }
        }
        .opacity(drop.phase == .idle ? 0 : 1)
        .keyframeAnimator(initialValue: 0.0, trigger: drop.refusals) { [reduceMotion] content, offset in
            content.offset(x: reduceMotion ? 0 : offset)
        } keyframes: { _ in
            KeyframeTrack {
                for offset in [-9.0, 8, -5, 3, 0] { CubicKeyframe(offset, duration: 0.07) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var color: Color { drop.phase == .refused ? .red : .accentColor }
}
