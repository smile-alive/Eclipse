import CoreGraphics
import Testing

@testable import EclipseCore

struct SelectionTests {
    private struct Item: Identifiable, Equatable { let id: Int }

    private func selection(_ ids: Set<Int>) -> Selection<Int> {
        var selection = Selection<Int>()
        selection.ids = ids
        return selection
    }

    @Test func clickReplacesAndCommandClickToggles() {
        var selection = Selection<Int>()
        selection.click(1, isAdding: false)
        selection.click(3, isAdding: true)
        #expect(selection.ids == [1, 3])
        selection.click(1, isAdding: true)
        #expect(selection.ids == [3])
        selection.click(2, isAdding: false)
        #expect(selection.ids == [2])
    }

    @Test func pressingInsideTheSelectionKeepsItUntilRelease() {
        var selection = selection([1, 2, 3])
        selection.press(2, isAdding: false)
        #expect(selection.ids == [1, 2, 3])
        selection.release(2)
        #expect(selection.ids == [2])
    }

    @Test func pressingOutsideTheSelectionTakesEffectAtOnce() {
        var selection = selection([1, 2, 3])
        selection.press(4, isAdding: false)
        #expect(selection.ids == [4])
        selection.release(4)
        #expect(selection.ids == [4])
    }

    @Test func commandPressTogglesOnceAndReleaseChangesNothing() {
        var selection = selection([1, 2])
        selection.press(2, isAdding: true)
        #expect(selection.ids == [1])
        selection.release(2)
        #expect(selection.ids == [1])
        selection.press(3, isAdding: true)
        selection.release(3)
        #expect(selection.ids == [1, 3])
    }

    /// 按住后移出图标再松手，不会收到 `release`。
    @Test func abandonedPressDoesNotAffectTheNextOne() {
        var selection = selection([1, 2, 3])
        selection.press(2, isAdding: false)
        selection.press(2, isAdding: true)
        selection.release(2)
        #expect(selection.ids == [1, 3])
    }

    /// 双击的第一下是一次普通单击，第二下是 `doubleClick`。
    @Test func doubleClickKeepsTheSelectionItStartedIn() {
        func click(_ id: Int, in selection: inout Selection<Int>) {
            selection.press(id, isAdding: false)
            selection.release(id)
        }

        var inside = selection([1, 2, 3])
        click(2, in: &inside)
        inside.doubleClick(2)
        #expect(inside.ids == [1, 2, 3])

        var outside = selection([1, 2, 3])
        click(4, in: &outside)
        outside.doubleClick(4)
        #expect(outside.ids == [4])

        var narrowed = selection([1, 2, 3])
        click(2, in: &narrowed)
        click(2, in: &narrowed)
        narrowed.doubleClick(2)
        #expect(narrowed.ids == [2])
    }

    @Test func secondaryClickKeepsTheSelectionOnlyFromInsideIt() {
        var selection = selection([1, 3])
        selection.secondaryClick(3)
        #expect(selection.ids == [1, 3])
        selection.secondaryClick(2)
        #expect(selection.ids == [2])
    }

    /// 0...6 每行三个，`offset` 是方向键移动的格数。
    @Test(
        arguments: [
            ([], 1, [0]), ([], -3, [6]), ([1], 1, [2]), ([1], 3, [4]), ([1, 3], 1, [4]), ([1, 3], -1, [0]),
            ([0], -1, [0]), ([5], 3, [5]), ([4, 6], 1, [4, 6]),
        ] as [(Set<Int>, Int, Set<Int>)])
    func arrowsMoveFromTheNearestEnd(start: Set<Int>, offset: Int, expected: Set<Int>) {
        var selection = selection(start)
        selection.move(by: offset, in: Array(0...6))
        #expect(selection.ids == expected)
    }

    @Test func arrowsDoNothingInAnEmptyList() {
        var selection = Selection<Int>()
        selection.move(by: 1, in: [])
        #expect(selection.isEmpty)
    }

    @Test func actionsApplyToTheWholeSelectionOnlyFromInsideIt() {
        let items = (0...4).map(Item.init)
        #expect(selection([3, 1]).targets(of: items[1], in: items) == [items[1], items[3]])
        #expect(selection([3, 1]).targets(of: items[2], in: items) == [items[2]])
    }
}

struct TileLayoutTests {
    /// 每格 100 宽，行距 150，图标 60×80，左侧留白 10，顶部留白 20。
    private func layout(width: CGFloat) -> TileLayout {
        TileLayout(
            width: width, minimumCellWidth: 100, rowHeight: 150, margin: CGSize(width: 10, height: 20),
            target: CGSize(width: 60, height: 80))
    }

    @Test(arguments: [(0, 1), (99, 1), (100, 1), (299, 2), (300, 3)] as [(CGFloat, Int)])
    func columnsFollowTheWidth(width: CGFloat, columns: Int) {
        #expect(layout(width: width).columns == columns)
    }

    @Test func areaHitsOnlyTheIconsItTouches() {
        let layout = layout(width: 300)
        // 第一项占 x 30...90、y 20...100，第二行从 y 170 开始。
        #expect(layout.indices(in: CGRect(x: 0, y: 0, width: 29, height: 400), count: 7).isEmpty)
        #expect(layout.indices(in: CGRect(x: 0, y: 0, width: 31, height: 21), count: 7) == [0])
        #expect(layout.indices(in: CGRect(x: 0, y: 101, width: 310, height: 68), count: 7).isEmpty)
        #expect(layout.indices(in: CGRect(x: 0, y: 0, width: 200, height: 171), count: 7) == [0, 1, 3, 4])
        #expect(layout.indices(in: CGRect(x: 0, y: 0, width: 310, height: 1000), count: 7) == Array(0..<7))
    }

    @Test func iconsStayCenteredWhenCellsAreWider() {
        // 两列各 125 宽，中线在 72.5 和 197.5。
        let layout = layout(width: 250)
        #expect(layout.indices(in: CGRect(x: 41, y: 30, width: 1, height: 1), count: 2).isEmpty)
        #expect(layout.indices(in: CGRect(x: 43, y: 30, width: 1, height: 1), count: 2) == [0])
        #expect(layout.indices(in: CGRect(x: 168, y: 30, width: 1, height: 1), count: 2) == [1])
    }
}
