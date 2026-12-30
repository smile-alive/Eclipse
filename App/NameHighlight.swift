import SwiftUI

/// 选中时文件名的底色。和访达一样贴着每一行的宽度，两行连成一块，拐角都是圆的。
struct NameHighlight: TextRenderer {
    let color: Color

    private static let radius: CGFloat = 5
    private static let margin: CGFloat = 5

    /// 不设 `displayPadding`：多行居中时它会把文字往右推。底色超出文字的部分不设也能画出来。
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let bounds = layout.map(\.typographicBounds.rect)
        // 换行处的空格也算在行宽里，会让右边多出一截。末行没有空格，以它的中线为准左右对称。
        let center = bounds.last?.midX ?? 0
        let lines = bounds.map { line in
            let half = center - line.minX + Self.margin
            return CGRect(x: center - half, y: line.minY, width: 2 * half, height: line.height)
        }
        context.fill(Self.outline(of: lines), with: .color(color))
        for line in layout { context.draw(line) }
    }

    /// 沿右边从上到下、再沿左边从下到上绕一圈，拐角统一倒圆。各行都是居中的，左右对称。
    static func outline(of lines: [CGRect]) -> Path {
        guard var last = lines.first else { return Path() }
        var rows = [last]
        for line in lines.dropFirst() {
            // 宽度差不到两个圆角时放不下拐角，对齐成一样宽。
            if abs(line.width - last.width) < 4 * radius {
                let merged = last.union(line)
                rows[rows.count - 1] = merged
                last = merged
            } else {
                last = CGRect(x: line.minX, y: last.maxY, width: line.width, height: line.maxY - last.maxY)
                rows.append(last)
            }
        }
        let right = rows.flatMap { [CGPoint(x: $0.maxX, y: $0.minY), CGPoint(x: $0.maxX, y: $0.maxY)] }
        let left = rows.reversed().flatMap { [CGPoint(x: $0.minX, y: $0.maxY), CGPoint(x: $0.minX, y: $0.minY)] }
        let corners = right + left
        return Path { path in
            path.move(to: CGPoint(x: rows[0].midX, y: rows[0].minY))
            for (corner, next) in zip(corners, corners.dropFirst() + [CGPoint(x: rows[0].midX, y: rows[0].minY)]) {
                path.addArc(tangent1End: corner, tangent2End: next, radius: radius)
            }
            path.closeSubpath()
        }
    }
}
