import Foundation

enum AutoLockDelay: Int, CaseIterable {
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900
    case thirtyMinutes = 1800
    case oneHour = 3600
    /// 不用 0，没有设置过时读出来就是 0。
    case never = -1

    static let key = "autoLockDelay"
    static let standard = AutoLockDelay.fiveMinutes

    static var current: AutoLockDelay {
        AutoLockDelay(rawValue: UserDefaults.standard.integer(forKey: key)) ?? standard
    }

    var limit: Duration? { self == .never ? nil : .seconds(rawValue) }

    var name: LocalizedStringResource {
        switch self {
        case .oneMinute: "1 minute"
        case .fiveMinutes: "5 minutes"
        case .fifteenMinutes: "15 minutes"
        case .thirtyMinutes: "30 minutes"
        case .oneHour: "1 hour"
        case .never: "Never"
        }
    }
}
