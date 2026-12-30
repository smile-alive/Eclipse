import Foundation

enum IconSize: Int, CaseIterable {
    case tiny = 48
    case small = 64
    case medium = 80
    case large = 96
    case huge = 128

    static let key = "iconSize"

    var side: CGFloat { CGFloat(rawValue) }
    var smaller: IconSize? { Self.allCases.last { $0.rawValue < rawValue } }
    var larger: IconSize? { Self.allCases.first { $0.rawValue > rawValue } }
}
