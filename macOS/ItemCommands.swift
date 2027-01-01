import EclipseCore
import SwiftUI

struct ItemCommands: Commands {
    let library: Library

    @AppStorage(IconSize.key) private var iconSize = IconSize.medium

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add…") { library.isPicking = true }
                .keyboardShortcut("o")
                .disabled(!isReady)
            Button("Open", action: open)
                .keyboardShortcut(.downArrow)
                .disabled(!isReady || library.selection.isEmpty)
            Button(.remove(quittingApp: library.isAnyRunning(library.selectedItems)), action: remove)
                .keyboardShortcut(.delete)
                .disabled(!isReady || library.selection.isEmpty)
            Divider()
            Button("Lock", action: library.lock)
                .keyboardShortcut("l")
                .disabled(!isReady)
        }
        CommandGroup(replacing: .toolbar) {
            Button("Zoom In") { iconSize = iconSize.larger ?? iconSize }
                .keyboardShortcut("+")
                .disabled(!isReady || library.items.isEmpty || iconSize.larger == nil)
            Button("Zoom Out") { iconSize = iconSize.smaller ?? iconSize }
                .keyboardShortcut("-")
                .disabled(!isReady || library.items.isEmpty || iconSize.smaller == nil)
        }
        CommandGroup(replacing: .help) {}
    }

    private var isReady: Bool {
        library.isUnlocked && library.failure == nil && !library.isPicking && !library.isInSettings
    }

    private func open() {
        Task { await library.open(library.selectedItems) }
    }

    private func remove() {
        Task { await library.remove(library.selectedItems) }
    }
}
