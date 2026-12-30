public import CoreGraphics

/// 网格里每一项的位置。滚出窗口的格子不会创建，量不到，所以直接算。
public struct TileLayout: Sendable {
    /// 所有列加起来的宽度，不含两侧留白。
    private let width: CGFloat
    /// 相邻两行顶部的距离。
    private let rowHeight: CGFloat
    /// 内容左侧和顶部的留白。
    private let margin: CGSize
    /// 每一项能被框选到的范围，在格子里水平居中、靠上对齐。
    private let target: CGSize

    public let columns: Int

    public init(width: CGFloat, minimumCellWidth: CGFloat, rowHeight: CGFloat, margin: CGSize, target: CGSize) {
        self.width = width
        self.rowHeight = rowHeight
        self.margin = margin
        self.target = target
        columns = max(1, Int(width / minimumCellWidth))
    }

    public func indices(in area: CGRect, count: Int) -> [Int] {
        (0..<count).filter { frame(at: $0).intersects(area) }
    }

    private func frame(at index: Int) -> CGRect {
        let (row, column) = index.quotientAndRemainder(dividingBy: columns)
        let center = margin.width + width / CGFloat(columns) * (CGFloat(column) + 0.5)
        return CGRect(
            origin: CGPoint(x: center - target.width / 2, y: margin.height + CGFloat(row) * rowHeight), size: target)
    }
}
