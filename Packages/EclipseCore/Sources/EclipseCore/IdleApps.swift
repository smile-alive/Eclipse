/// 找出已经退出、可以重新藏好的 App。连续两次检查都没在用才算，免得撞上 App 重启或更新程序刚要启动的间隙。
public struct IdleApps: Sendable {
    private var idle: Set<HiddenItem.ID> = []

    public init() {}

    /// 每隔几秒调用一次。
    public mutating func check(_ opened: [HiddenItem], _ processes: RunningProcesses) -> [HiddenItem] {
        let quit = opened.filter { !processes.isUsing($0) }
        defer { idle = Set(quit.map(\.id)) }
        return quit.filter { idle.contains($0.id) }
    }
}
