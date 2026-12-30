import SwiftUI

/// 排在最后一个图标后面的虚线格，点它选取要隐藏的东西。
struct AddTile: View {
    let size: IconSize
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: size.side / 4))
                .foregroundStyle(.secondary)
                .frame(width: size.side * 0.8, height: size.side * 0.8)
                .overlay {
                    RoundedRectangle(cornerRadius: size.side / 5)
                        .strokeBorder(.secondary, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                }
                .frame(width: size.side, height: size.side)
                .padding(TileButtonStyle.margin)
        }
        .buttonStyle(TileButtonStyle(size: size))
        .accessibilityLabel("Add")
    }
}
