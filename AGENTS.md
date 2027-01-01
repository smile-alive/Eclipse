# Eclipse 开发指南

Eclipse 是 macOS 27 上的菜单栏工具，用 Swift 和 SwiftUI 写成，用来隐藏第三方 App、文件和文件夹。

动手前先读 [README.zh-CN.md](README.zh-CN.md)，了解它做什么、怎么用。再读 [docs/prd.md](docs/prd.md)，每个功能的规则和边界情况都写在那里。这份文档只讲改代码时要知道的事。

文中有三个词会反复出现，代码注释里也这样用：

- **本体**：被移动的那个 App、文件或文件夹。
- **仓库**：存放本体的文件夹 `~/Library/.eclipse.noindex`。
- **藏好**：App 处于搜不到的状态。

## 最重要的事：不能丢用户的数据

Eclipse 移动的是用户真实的 App 和文件，出一次错就可能找不回来。所以下面几条没有例外。

**移动本体只用 `Rename.move`。** 它只在同一个卷内改名，目标已经存在就失败。`FileManager.moveItem` 跨卷时会先复制再删除，不能用。

**不删除、不覆盖本体，也不碰 App 的数据目录。** 清理隐藏文件夹时，只删 Eclipse 自己写的文件，做法见 `Vault.discard`。

**先写记录，再移动。** `record.plist` 要先落到磁盘上，这样任何一步断电都能恢复。改了移动流程，就要补一个中途中断的测试。

**本体移好之后，后面的失败不能让流程停下。** Dock、登记表或侧边栏更新失败时，照常做完其余步骤，最后再报告。

**读不到现有的 Dock 列表，就不要写 Dock。** 硬写会清空用户的 Dock。

还有一点：开发机上的仓库里可能有用户真正隐藏的东西。不要拿它试代码，也不要手动改动或删除里面的任何文件。

## 跑起来

```sh
make hooks   # 每次提交前自动跑 make lint，克隆后跑一次
make check   # lint、测试、构建
make run     # 启动 Debug 版，要先设置 APP_TEAM_ID
```

签名用的 Team ID 从环境变量 `APP_TEAM_ID` 读，设置方法见 [README.zh-CN.md](README.zh-CN.md) 的「安装」。没设置时，`make build` 和 `make check` 用临时签名，只能确认编译通过，`make run`、`make install` 和 `make dmg` 会报错退出。Xcode 读不到这个变量，所以需要签名的构建都用 `make`。

`APP_BUNDLE_PREFIX` 平时不要设置。它会改变 App 的标识符，系统会把 Eclipse 当成另一个 App，重新询问权限，但用的还是同一个仓库。

`Eclipse.xcodeproj` 是从 `project.yml` 生成的，改工程设置要改 `project.yml`。增删文件后跑 `make generate`，`make build` 也会自动先生成一遍。

Debug 版和 Release 版的标识符相同，用的是同一个仓库，同时开着会互相干扰。`make run` 会先退出正在运行的那个。

编辑器里常会看到 `No such module 'EclipseCore'` 或 `Cannot find type`，多半是 SourceKit 误报，以 `make build` 的结果为准。

其他命令：

| 命令 | 作用 |
| --- | --- |
| `make generate` | 生成 `Eclipse.xcodeproj` |
| `make build` | 构建 Debug 版 |
| `make test` | 运行 EclipseCore 的单元测试 |
| `make lint` | 检查格式和 lint 规则，有任何问题都算失败 |
| `make format` | 直接改写源码，统一格式 |
| `make dmg` | 构建 Release 版，打包成 `build/Eclipse-<版本>.dmg` |
| `make install` | 构建 Release 版，替换 `/Applications/Eclipse.app` 并启动 |
| `make clean` | 把构建产物和生成的工程移到废纸篓 |

`make dmg` 需要 Python 3，第一次运行时会把 dmgbuild 装到 `build/` 里。打出来的 DMG 只有开发证书签名，没有公证，只适合装在自己的 Mac 上。

## 隐藏是怎么做到的

什么东西不能添加、什么时候不能移出、失败后东西在哪里，这些产品规则都在 [docs/prd.md](docs/prd.md) 的第 4 节。这里只讲本体在仓库里怎么放。

每样东西在仓库里有自己的文件夹，名字是一个 UUID。里面的 `record.plist` 记着它原来的路径，以及它在 Dock 和侧边栏里的位置。

**App 有两种形态。** 藏好时叫 `app.bundle`，系统认不出它是 App，图标另存在旁边的 `icon.png` 里。打开时改名为 `Applications/<名字>.app` 再启动，退出后又改回 `app.bundle`。它始终没有离开仓库，移出时才回到原路径。

**文件和文件夹只有一种形态。** 它们放在 `Files/<原名>`，打开和移出用的都是这一份。

## 代码在哪里

规则和计算放在 `EclipseCore`，界面放在 `macOS`，图标和界面文字放在 `Shared`。`macOS` 没有测试 target，所以能脱离界面说清楚的逻辑都要写进 Core，这样才测得到。

| 要改什么 | 去哪里 |
| --- | --- |
| 隐藏、移出、打开的流程 | `Vault.swift`，启动和退出 App 在 `Launching.swift` |
| 隐藏文件夹里的结构和记录 | `HiddenItem.swift` |
| 哪些东西不能添加 | `Obstacle.swift`，对应的说明文字在 `macOS/VaultError+Reason.swift` |
| App 和文件的不同处理 | `Category.swift` |
| Dock、登记表、侧边栏、最近使用 | `Desktop.swift`、`SharedFileLists.swift` |
| 退出后何时重新藏好 | `IdleApps.swift` |
| 选中规则、网格位置 | `Selection.swift`、`TileLayout.swift` |
| 解锁、排队、提醒等界面状态 | `macOS/Library.swift` |
| 图标网格、单个图标、框选 | `macOS/ItemGrid.swift`、`ItemTile.swift`、`MarqueeSelection.swift` |
| 拖进窗口 | `macOS/DropTarget.swift`、`DropHighlight.swift` |
| 菜单和快捷键 | `macOS/ItemCommands.swift` |
| 自动锁定 | 计时在 `AutoLock.swift`，时限的选项在 `macOS/AutoLockDelay.swift` |
| 设置窗口、登录时打开 | `macOS/SettingsView.swift`、`LoginItem.swift` |
| 启动、Dock 图标、焦点、关窗、睡眠和退出 | `macOS/AppDelegate.swift` |

App、文件和文件夹走同一套流程，差异都收在 `Category` 里，不要为某一种另写一份。

所有磁盘改动都经过 `Library.change` 排队，一次只做一件。排队期间情况可能会变，例如 App 已经被重新藏好，所以传给 `Vault` 的项目可能是过时的。`restore`、`open` 和 `sealIfIdle` 都会按 id 重新查找，新加的操作也要这样做。

## 容易踩的坑

**比较路径时多出一个斜杠。** `path` 和 `path(percentEncoded:)` 会保留文件夹末尾的斜杠，比较和拼接都会出错。统一用 `URL.fileSystemPath`。

**有两个名字不能随便改。** `app.bundle` 和 `Applications/<名字>.app` 都是特意选的，原因写在 `HiddenItem.swift` 里。

**每次隐藏 App 都要换一个新的外层文件夹。** Spotlight 按文件编号追踪 App，只改名会留下旧条目。见 `OuterFolder.swift`。

**不要直接链接 `LSSharedFileList`。** 它已经弃用，但没有替代品。现在的做法是运行时查找，找不到就跳过。如果直接链接，系统哪天移除它，App 一启动就会崩溃。

**运行中的 App 不能只看 `NSWorkspace`。** 主程序是脚本的 App 不在它的列表里，刚下载的 App 会从随机位置运行。判断都走 `RunningProcesses`。

**窗口焦点的切换顺序不要随意调整。** 窗口打开期间 Eclipse 是普通 App（`.regular`），关窗后变回菜单栏 App（`.accessory`）。现在的先后顺序是试出来的。改动之后，要确认解锁时窗口不会被别的 App 盖住。

**主窗口由 `AppDelegate` 打开。** 登录时启动不能出现窗口，而 SwiftUI 在启动事件到达之前就决定了要不要显示。不要加 `.restorationBehavior(.disabled)`，那样窗口的大小和位置不再保存。

**窗口高度要先减掉标题栏。** SwiftUI 会在内容高度上再加标题栏，而解锁前后的标题栏高度不同，所以 `RootView` 先减掉它。

**`NameHighlight` 故意不设 `displayPadding`。** 设了以后，多行居中的文字会偏右。

**App 和 Core 的并发默认值不同。** App 默认在 MainActor 上，慢的操作要放进 `Library.offMain`。Core 没有默认隔离。

**DMG 的背景图要改名。** 访达开着「显示隐藏文件」时，会把 `.background.tiff` 列出来，窗口就多出滚动条。`DMG/settings.py` 在打包时把它改成了 `._` 开头的名字。

## 做事的方式

Eclipse 只做一件事：把东西藏进来，能打开，能移出。操作只有添加、打开和移出，不往里加别的功能。

写代码时选能满足当前需求的最简单写法，不为以后可能用到的情况加抽象、配置项或开关。过时的代码直接删掉，不留兼容层，也不注释掉备用。一次改动只做一件事，不顺手重构无关的代码。

修 bug 要先找到根因，在共用的地方改一次，再看看同样的写法还出现在哪里。加延时或吞掉错误，只会让现象暂时消失。

新逻辑要带测试，先写能说明问题的测试，再改实现。

不加第三方依赖。系统没有公开 API 时，先看系统自带的工具或接口能不能用，再写明为什么这样做。

如果改动会影响用户数据、权限或交互方式，先说明方案和风险，得到确认再写。

## Swift

最低版本是 macOS 27，直接用最新的 API，不为旧系统写兼容代码。

编译和 lint 都不能有警告，也不要用抑制警告的办法绕过去。格式交给 `make format`，行宽 120，缩进 4 个空格。

- 不强制解包，不用 `try!`，不用隐式解包的可选值。
- 默认用 `struct` 和 `enum`。只有要共享状态时才用 `final class`，并加上 `@Observable`。
- 并发只用 `async`/`await` 和 `Task`，不用 `DispatchQueue` 和回调。
- 一个文件只放一个主要类型，文件名和类型名相同。只有扩展的文件按用途命名，例如 `Launching.swift`、`VaultError+Reason.swift`。
- 能不公开就不公开。Core 里只有界面用得到的接口才标 `public`，接口用到 Foundation 类型时写 `public import Foundation`。
- 命名用完整的词，布尔值以 `is`、`has`、`can` 开头。名字能说清楚的，就不用注释补充。

### 出错时怎么办

Core 抛出 `VaultError`，`Failure` 把它变成标题和原因，再由界面统一弹出。一次处理多项时，所有失败合并成一条提醒。

会影响用户数据的失败必须抛出。`try?` 只用在失败了也不影响结果的地方，如果不明显，用注释写明原因。

锁定时不弹提醒，否则隐藏项目的名字会露出来。

### 注释

注释用中文，只写代码里看不出来的东西：为什么这样做、有什么限制、系统有什么特殊行为。不复述代码，不写修改记录，不留 TODO。如果删掉一条注释也不影响理解，就不要写它。

### SwiftUI

视图只负责显示和转发操作，规则放 Core，状态放 `Library`。

能用 SwiftUI 的就不用 AppKit。控制窗口、焦点和 Dock 图标的代码集中在 `AppDelegate`，视图里只直接读取系统信息，例如文件图标和按键状态。

不用 `AnyView`、`ObservableObject` 和已弃用的修饰符。读取尺寸用 `onGeometryChange`，不用 `GeometryReader`。

重复的样式和手势写成 `ButtonStyle`、`ViewModifier` 或 `Transition`。可以参考 `TileButtonStyle`、`MarqueeSelection` 和 `ZoomTransition`。

## 界面

遵循 Apple HIG。拿不准时就看访达怎么做：单击选中，双击打开，Cmd 单击和框选多选，方向键移动，Esc 取消。

**少用文字。** 能用图标、动画和图片说明的，就不加文字，也不加引导和提示条。

**颜色只用系统颜色和强调色。** 不写死色值，浅色和深色都要看过。`accentColor` 表示可以放下，红色表示不能放，绿色圆点表示正在运行，灰底表示选中，图标没有悬停效果。同一时间，界面上只出现一个强调色的框或圈。

**圆角要同心。** 内圆角等于外圆角减去边距，同一层的圆角取同样的值。

**动画只用来说明发生了什么。** 时长在 0.15 到 0.5 秒之间，点击选中不加动画。有位移或缩放的动画都要处理「减弱动态效果」。

**窗口有上下限，内容超出时滚动。** 图标大小只用 `IconSize` 里的几档。

**不用鼠标、看不见屏幕也要能用。** 添加、打开和移出都能用键盘完成。只有图标的按钮要有标签，装饰图片对 VoiceOver 隐藏，状态写进 `accessibilityValue`。

## 文案

英文是源语言，中文是翻译，其他语言显示英文。命令行构建不会更新翻译表，新增文字后，要在 `Shared/Localizable.xcstrings` 里手动加上中文。

用短句，像平时说话那样写。先说怎么了，再说怎么办，例如「文件夹里有程序正在运行，请先退出。」不写内部细节、客套话和感叹号。

英文的菜单、按钮和提醒标题每个词首字母大写，正文只大写句首。撇号和引号用 `’`、`“ ”`，还要继续操作的命令后面加 `…`。中文引号用「」。

同一件事只用一个词：

| 中文 | 英文 | 不要写成 |
| --- | --- | --- |
| 添加 | Add | 隐藏、导入 |
| 移出 | Remove from Eclipse | 恢复、取消隐藏、删除 |
| 打开 | Open | 启动、运行 |
| 锁定、解锁 | Lock、Unlock | 登录、退出登录 |
| 项目 | Item | 条目、对象 |

## 测试

```sh
make test
swift test --package-path Packages/EclipseCore --filter VaultTests   # 只跑一组
```

测试用 Swift Testing 写，名字是一句结论，例如 `restoreNeverOverwritesAnAppAtTheOriginalPath`。

单元测试只用临时目录和 `FakeDesktop`，不碰真实的 Dock，新测试也要这样。系统读取图标时会自动登记假 App，所以测试结束时只在真实的登记表里注销它们。仓库测试写在 `VaultTests` 或它的扩展里。这一组必须逐个运行（`.serialized`），因为并行时系统登记假 App 会互相等待，整个测试会卡住。

### 测试界面

测试界面要用假数据，不要解锁真实的仓库。可以写一个临时小程序，把 `macOS` 里的视图编译进去，用环境变量 `CFFIXED_USER_HOME` 把用户目录换成临时目录。程序开头要确认 `URL.homeDirectory` 真的换了。

换用户目录只能隔离文件，系统登记表仍然是真的。所以不要拿真实的 App 试，试完用 `lsregister -u` 注销测试 App。

App 不在前台时，SwiftUI 的点击和拖动手势收不到用 `NSEvent` 合成的鼠标事件，只有按钮能收到。如果测试里手势没反应，先别急着认定代码有错。

## 改完之后

1. 跑 `make check`，要全部通过，没有警告。
2. 如果改了移动、打开或重新藏好的流程，用测试 App 走一遍：添加、打开、退出后自动藏好、运行中移出。
3. 如果改了界面，看一遍浅色、深色和长文件名。窗口的样子变了，还要更新 `docs/images` 里的截图。截图只用虚构的文件，不要拍到真实的仓库。
4. 如果改了行为、快捷键或限制，同时更新 `docs/prd.md`、`README.md` 和 `README.zh-CN.md`。踩到新的坑，记到这份文档里。

提交用 Conventional Commits，一个主题一次提交，不混入无关的改动。历史保持单线，不产生 merge commit。Team ID、`build/` 和生成的 `Eclipse.xcodeproj` 不要提交。
