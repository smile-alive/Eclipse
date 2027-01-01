/// 列表里选中了哪些项目，规则和访达一致。
public struct Selection<ID: Hashable & Sendable>: Equatable, Sendable {
    public var ids: Set<ID> = []
    /// 最近一次单击之前的选中项。
    private var idsBeforeClick: Set<ID> = []
    /// 按住的选中项，松手时才只留它一个。
    private var pressed: ID?

    public init() {}

    public var isEmpty: Bool { ids.isEmpty }
    public func contains(_ id: ID) -> Bool { ids.contains(id) }

    /// 按下时就生效。只有按在选中项上例外，多选要保留到松手。
    public mutating func press(_ id: ID, isAdding: Bool) {
        pressed = !isAdding && contains(id) ? id : nil
        if pressed == nil { click(id, isAdding: isAdding) }
    }

    public mutating func release(_ id: ID) {
        if pressed == id { click(id, isAdding: false) }
        pressed = nil
    }

    public mutating func click(_ id: ID, isAdding: Bool) {
        idsBeforeClick = ids
        if isAdding { ids.formSymmetricDifference([id]) } else { ids = [id] }
    }

    /// 双击的第一下已经把多选清成了一个。双击的是原来选中的某一项时，恢复原来的多选。
    public mutating func doubleClick(_ id: ID) {
        if idsBeforeClick.contains(id) { ids = idsBeforeClick }
    }

    /// 右键点在选中项上时保留多选，菜单作用于全部选中项。
    public mutating func secondaryClick(_ id: ID) {
        if !contains(id) { ids = [id] }
    }

    /// 按列表的顺序移动，选中多个时从靠近移动方向的那个算起。还没有选中时，向后选第一个，向前选最后一个。
    public mutating func move(by offset: Int, in list: [ID]) {
        guard let current = offset > 0 ? list.lastIndex(where: contains) : list.firstIndex(where: contains) else {
            if let id = offset > 0 ? list.first : list.last { ids = [id] }
            return
        }
        if list.indices.contains(current + offset) { ids = [list[current + offset]] }
    }

    public func targets<Item: Identifiable>(of item: Item, in list: [Item]) -> [Item] where Item.ID == ID {
        contains(item.id) ? list.filter { contains($0.id) } : [item]
    }
}
