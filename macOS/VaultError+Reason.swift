import EclipseCore
import Foundation

extension VaultError {
    var reason: String {
        switch self {
        case .unsupported: String(localized: "It’s a symbolic link, is inside an app, or no longer exists.")
        case .running: String(localized: "Quit the app first.")
        case .inUse: String(localized: "A program in this folder is running. Quit it first.")
        case .blocked(let obstacle): obstacle.reason
        case .nameTaken:
            String(
                localized:
                    "An item with the same name is already in its original location. Rename or move that item, then try again."
            )
        case .folderMissing(let path):
            String(
                localized:
                    "The folder “\((path as NSString).abbreviatingWithTildeInPath)” no longer exists. Create it again, then try again."
            )
        case .notPermitted(.appManagement):
            String(localized: "Eclipse needs App Management permission. Turn it on, then try again.")
        case .notPermitted(.filesAndFolders):
            String(localized: "Eclipse needs permission to access this folder. Turn it on, then try again.")
        case .moveFailed(let detail): String(localized: "The item couldn’t be moved. Try again. (\(detail))")
        case .desktopNotUpdated:
            String(localized: "The item was moved, but its Dock icon or registration wasn’t updated.")
        }
    }
}

extension Obstacle {
    fileprivate nonisolated var reason: String {
        switch self {
        case .itself: String(localized: "It’s Eclipse itself.")
        case .systemExtension: String(localized: "It includes a system extension.")
        case .containsApp: String(localized: "This folder contains apps. Add the apps instead.")
        case .protectedFolder: String(localized: "macOS or other apps need it to stay where it is.")
        case .backgroundService: String(localized: "A background service relies on its location.")
        case .needsAdministrator: String(localized: "Moving it requires an administrator.")
        case .inCloud: String(localized: "It’s in iCloud Drive or another cloud service.")
        case .onAnotherVolume: String(localized: "It’s on a different disk.")
        case .locked: String(localized: "It’s locked. Unlock it, then try again.")
        }
    }
}
