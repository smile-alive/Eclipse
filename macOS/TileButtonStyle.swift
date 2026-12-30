import SwiftUI

/// 灰底只衬在图标后面，图标不动。
struct TileButtonStyle: ButtonStyle {
    let size: IconSize
    var isSelected: Bool?
    var press: () -> Void = {}

    /// 灰底比图标每边多出的宽度。
    static let margin: CGFloat = 6

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(alignment: .top) {
                RoundedRectangle(cornerRadius: size.side / 8)
                    .fill(.primary.opacity(isSelected ?? configuration.isPressed ? 0.12 : 0))
                    .frame(width: size.side + 2 * Self.margin, height: size.side + 2 * Self.margin)
            }
            .contentShape(.rect)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { press() }
            }
    }
}
