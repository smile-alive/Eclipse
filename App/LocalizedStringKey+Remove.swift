import SwiftUI

extension LocalizedStringKey {
    static func remove(quittingApp: Bool) -> LocalizedStringKey {
        quittingApp ? "Quit and Remove from Eclipse" : "Remove from Eclipse"
    }
}
