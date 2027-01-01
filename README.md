<div align="center">
  <img src="docs/images/icon.png" width="128" alt="Eclipse app icon">
  <h1>Eclipse</h1>
  <p>Hide apps, files and folders on your Mac, and open them from one locked window.</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-27%2B-0A84FF?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="macOS 27 or later">
    <img src="https://img.shields.io/badge/chip-Apple%20Silicon-0A84FF?style=flat-square" alt="Requires Apple Silicon">
    <img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&amp;logo=swift&amp;logoColor=white" alt="Written in Swift 6">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-34C759?style=flat-square" alt="MIT license"></a>
  </p>
  <p>English | <a href="README.zh-CN.md">简体中文</a></p>
  <img src="docs/images/window-en.png" width="720" alt="The Eclipse window with four apps, a folder and four files. Slack and two photos are selected, and a green dot shows that Telegram is running">
</div>

Drag an app, a file or a folder into Eclipse, and it disappears from the rest of your Mac. You won't find it in its old folder, the Dock, the Finder sidebar or Spotlight. Other software, such as an uninstaller, won't list it either.

## Features

You can still use everything you hide. Double-click an app in Eclipse to run it. A few seconds after you quit the app, Eclipse hides it again. Files open in their usual app, and your edits are saved to the hidden file. To look at a file without opening it, press Space.

The window needs Touch ID or your Mac login password, and it locks again when you close it. It also locks after 5 minutes without use, and you can change that time in Settings. Settings can also open Eclipse when you log in, in which case only its menu bar icon appears. When you take something out of Eclipse, it goes back to the folder it came from, and to its old place in the Dock and the Finder sidebar.

### What you can't add

Eclipse refuses items that would break, or that it couldn't put back safely.

- **Some apps.** Quit a running app before you add it. Eclipse can't take apps that include a system extension, because macOS requires those to stay in `/Applications`. It also can't take system apps or anything else that only an administrator can move.
- **Items a background service depends on.** If a launchd settings file mentions the item's path, moving the item would stop that service.
- **Some folders.** Eclipse can't hide a folder that has apps directly inside it, so add the apps instead. If a program inside a folder is running, quit it first.
- **Anything in iCloud Drive or another cloud service.** Moving it out would delete it from the cloud and from your other devices.
- **Anything on another disk.** Moving between disks means copying and then deleting, and Eclipse never does that.
- **Places macOS relies on.** These are standard folders such as Desktop and Documents, and everything in Library.
- **Symbolic links, and files inside an app.**

### Is my data safe?

Eclipse never copies, deletes or overwrites what you hide. It moves each item by renaming it on the same disk. It doesn't touch the folders where apps keep their data.

Eclipse doesn't encrypt anything. Someone who can use your account and knows where to look can still open your hidden items.

## Install

There is no download yet, so you build Eclipse yourself. You need:

- An Apple Silicon Mac with macOS 27 or later
- Xcode 27 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen), which you can install with `brew install xcodegen`
- An Apple Development certificate

Clone this repository, open a terminal in it, and follow these steps.

1. Find your Team ID. This command prints your certificate, and the Team ID is the value after `OU`.

   ```bash
   security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
   ```

2. Add this line to your shell profile, such as `~/.zshrc`. Replace `<team id>` with your Team ID, then open a new terminal.

   ```bash
   export APP_TEAM_ID=<team id>
   ```

3. Build Eclipse, copy it to `/Applications` and open it.

   ```bash
   make install
   ```

To update later, pull the new code and run `make install` again. Your hidden items are stored outside the app, so they stay hidden.

## Getting started

| Unlock | Add |
| --- | --- |
| <img src="docs/images/locked-en.png" width="400" alt="The locked window with an Unlock button"> | <img src="docs/images/empty.png" width="400" alt="The empty window: a dashed frame around a folder, an app and a photo, with an add button below"> |

1. Click the Eclipse icon in the menu bar, choose **Open Eclipse** and unlock the window.
2. Drag something into the window, or press Cmd+O to choose it.
3. Double-click an item to open it. A green dot under an app means it is running.
4. To put an item back, select it and press Cmd+Delete, which is **Remove from Eclipse** in the menu. If it is a running app, Eclipse asks the app to quit first.

macOS asks for permission along the way. Before you can add an app, turn on Eclipse in **System Settings > Privacy & Security > App Management**. macOS also asks the first time you add something from Desktop, Documents or Downloads.

Selecting works as it does in Finder. Cmd-click items or drag a box around them to select several, then open or remove them all at once.

| Shortcut | What it does |
| --- | --- |
| Cmd+O | Choose items to add |
| Return or Cmd+Down Arrow | Open the selected items |
| Space | Preview a file or folder |
| Cmd+Delete | Remove the selected items from Eclipse |
| Arrow keys | Move the selection |
| Cmd+A | Select everything |
| Esc | Clear the selection |
| Cmd+Plus and Cmd+Minus | Make icons larger or smaller |
| Cmd+L | Lock the window |
| Cmd+Q | Close the window and keep Eclipse in the menu bar |
| Cmd+Comma | Open Settings |

### Good to know

**Close a file before you add it.** Eclipse can't tell whether another app is editing the file. If one is, that app may save a new copy in the old place. The same goes for databases such as a photo library.

**A running app is visible.** While a hidden app runs, its icon is in the Dock and macOS knows where it is. Links that lead back to the app, such as the last step of a web sign-in, need this to work. If you quit Eclipse while the app is still open, macOS keeps that record until you next open Eclipse.

**Don't let an app move itself.** A few apps ask to be moved to `/Applications`. If you agree, the app leaves Eclipse and is no longer hidden.

**Some traces stay behind.** An app's data stays in places such as `~/Library/Application Support/<name>`, where a search by name can find it. A cleaning tool may mistake that data for leftovers, so take the app out of Eclipse before you clean. Eclipse also can't clear the recent files list inside another app, or Finder's Go > Recent Folders menu.

**Finder may list items that don't open.** This happens when Spotlight's index is read-only and can't drop old entries. Spotlight does this when it thinks the disk is full, and it may not recover after you free some space. Run `mdutil -s /System/Volumes/Data` to check. If it says `Index is read-only`, this makes Spotlight look again:

```bash
sudo killall mds; sleep 5; sudo mdutil -i on /System/Volumes/Data
```

## FAQ

**Where are my hidden items?**
They are in `~/Library/.eclipse.noindex`. Each item has its own folder, with a `record.plist` that says where the item came from.

**Why won't an item go back?**
The alert tells you why. Usually the old folder is gone, something with the same name is already there, the app hasn't quit, or Eclipse is missing a permission. Fix that and try again.

**Can I get my items back without Eclipse?**
Yes. Open `~/Library/.eclipse.noindex` and look inside each item's folder.

- A file or folder is inside `Files`. Drag it out.
- An app is named `app.bundle`. Its `icon.png` and `record.plist` tell you which app it is. Rename it to `<name>.app` and drag it to Applications. If you opened the app recently, look in the `Applications` folder beside those files instead.
- If you see `fresh.bundle`, something interrupted Eclipse while it was hiding the app. If both bundles are there, move what is left in `app.bundle` into `fresh.bundle`, then treat `fresh.bundle` as the app. If you only see `fresh.bundle`, treat it as `app.bundle`.

## Uninstall

Take everything out first. Items you leave in Eclipse stay hidden after you delete the app.

1. Press Cmd+A, then Cmd+Delete, to put everything back.
2. Quit Eclipse from its menu bar icon.
3. Move Eclipse.app to the Trash.

## Development

`Eclipse.xcodeproj` is generated from `project.yml` and isn't checked in. You can build and test without setting `APP_TEAM_ID`. Xcode doesn't read that variable, so use `make` for any build that has to be signed.

```bash
make hooks       # check formatting before every commit
make generate    # generate the project
make check       # check formatting, test and build
make dmg         # pack build/Eclipse-<version>.dmg, needs Python 3
make help        # list all commands
```

The DMG isn't notarized, so macOS blocks it on other people's Macs.

| Path | Contents |
| --- | --- |
| `Packages/EclipseCore` | The rules for hiding, opening and removing items, with unit tests |
| `macOS` | The interface |
| `Shared` | The app icon and the interface text |
| `DMG` | The layout and background of the DMG window |
| `docs/prd.md` | How each feature behaves, in Chinese |

Bug reports, fixes and translations are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to set up the project and what to check before you send a change. To report a security problem or lost data, see [SECURITY.md](SECURITY.md).

## License

Eclipse is released under the [MIT License](LICENSE).
