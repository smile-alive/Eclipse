import SwiftUI

struct SettingsView: View {
    let library: Library

    @State private var loginItem = LoginItem()
    @AppStorage(AutoLockDelay.key) private var autoLockDelay = AutoLockDelay.standard
    @Environment(\.appearsActive) private var isWindowActive

    var body: some View {
        Form {
            Section {
                Toggle("Open at Login", isOn: $loginItem.isEnabled)
            } footer: {
                if let failure = loginItem.failure { Text(failure) }
            }
            Section {
                Picker("Auto-Lock", selection: $autoLockDelay) {
                    ForEach(AutoLockDelay.allCases, id: \.self) { Text($0.name) }
                }
            }
        }
        .formStyle(.grouped)
        // 分组的 Form 会低估内容的高度，放得下也会出现滚动条。
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 460)
        .onChange(of: isWindowActive, initial: true) { loginItem.refresh() }
        .onChange(of: autoLockDelay) { library.scheduleAutoLock() }
    }
}
