import EclipseCore
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var library: Library

    @State private var drop: DropTarget
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(library: Library) {
        self.library = library
        _drop = State(initialValue: DropTarget(library: library))
    }

    var body: some View {
        ZStack {
            if library.items.isEmpty {
                EmptyHint(isDropping: drop.phase != .idle) { library.isPicking = true }
                    .transition(.opacity)
            } else {
                ItemGrid(library: library, isDropping: drop.phase != .idle)
                    .opacity(drop.phase == .idle ? 1 : 0.45)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { DropHighlight(drop: drop) }
        .animation(.easeOut(duration: 0.2), value: drop.phase)
        .animation(.spring(duration: 0.4, bounce: reduceMotion ? 0 : 0.3), value: library.items.map(\.id))
        .contentShape(.rect)
        .dropDestination(for: URL.self) { urls, _ in drop.drop(urls) }
        .dropConfiguration(drop.configuration)
        .onDropSessionUpdated(drop.update)
        .sensoryFeedback(.alignment, trigger: drop.phase) { _, phase in phase == .accepted }
        .fileImporter(
            isPresented: $library.isPicking, allowedContentTypes: [.item, .folder], allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls): Task { await library.add(urls) }
            case .failure(let error): library.report(Failure(String(localized: "Can’t Add Items"), error))
            }
        }
        .fileDialogConfirmationLabel("Add")
        // 不能滚动的页面，系统会在工具栏下面画一条分隔线。
        .toolbarBackgroundVisibility(library.items.isEmpty ? .hidden : .automatic, for: .windowToolbar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Lock", systemImage: "lock", action: library.lock)
                    .help("Lock")
            }
        }
    }
}
