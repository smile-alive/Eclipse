/// 列表里选中了哪些项目，规则和访达一致。
public struct Selection<ID: Hashable & Sendable>: Equatable, Sendable {
    public var ids: Set<ID> = []

    public init() {}

    public var isEmpty: Bool { ids.isEmpty }
    public func contains(_ id: ID) -> Bool { ids.contains(id) }

    public mutating func click(_ id: ID, isAdding: Bool) {
        if isAdding { ids.formSymmetricDifference([id]) } else { ids = [id] }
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
