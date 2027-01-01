import SwiftUI

struct StatusLabel: View {
    let delegate: AppDelegate

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Image(nsImage: .statusIcon)
            .onAppear { delegate.receive(openWindow, openSettings) }
    }
}
