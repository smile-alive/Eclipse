import SwiftUI

/// 出现时从 `start` 倍大小变到原大小，消失时变到 `end` 倍，同时淡入淡出。打开「减弱动态效果」时只淡入淡出。
struct ZoomTransition: Transition {
    let start: Double
    let end: Double
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(reduceMotion ? 1 : scale(in: phase))
            .opacity(phase.isIdentity ? 1 : 0)
    }

    private func scale(in phase: TransitionPhase) -> Double {
        switch phase {
        case .willAppear: start
        case .identity: 1
        case .didDisappear: end
        }
    }
}
