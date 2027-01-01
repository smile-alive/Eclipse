<div align="center">
  <img src="docs/images/icon.png" width="128" alt="Eclipse 应用图标">
  <h1>Eclipse</h1>
  <p>把 Mac 上的 App、文件和文件夹藏起来，只在一个上锁的窗口里打开。</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-27%2B-0A84FF?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="macOS 27 或更高">
    <img src="https://img.shields.io/badge/%E8%8A%AF%E7%89%87-Apple%20Silicon-0A84FF?style=flat-square" alt="需要 Apple Silicon 芯片">
    <img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&amp;logo=swift&amp;logoColor=white" alt="使用 Swift 6">
    <a href="LICENSE"><img src="https://img.shields.io/badge/%E8%AE%B8%E5%8F%AF%E8%AF%81-MIT-34C759?style=flat-square" alt="MIT 许可证"></a>
  </p>
  <p><a href="README.md">English</a> | 简体中文</p>
  <img src="docs/images/window-zh-Hans.png" width="720" alt="Eclipse 窗口，里面有四个 App、一个文件夹和四个文件。Slack 和两张照片被选中，Telegram 下方的绿点表示正在运行">
</div>

把 App、文件或文件夹拖进 Eclipse，它就从 Mac 的其他地方消失了：原来的文件夹、程序坞、访达侧边栏和聚焦搜索里都找不到，卸载工具之类的软件也列不出它。

## 功能

藏起来的东西照样能用。在 Eclipse 里双击 App 就能运行，退出几秒后 Eclipse 会重新把它藏好。文件会用平时的 App 打开，修改直接存在藏着的那个文件里。不想打开的话，按空格可以预览。

打开窗口需要触控 ID 或 Mac 登录密码，关掉窗口就会重新锁上。窗口开着但 5 分钟没有操作，也会自动锁上，时间可以在设置里改。设置里还能让 Eclipse 在登录时打开，它会安静地待在菜单栏里。把东西移出 Eclipse，它会回到原来的文件夹，程序坞和访达侧边栏里的位置也会恢复。

### 哪些东西不能添加

有些东西一移走就会出问题，或者不能保证安全放回去，Eclipse 会拒绝添加。

- **部分 App。** 正在运行的 App 要先退出。带系统扩展的 App 不能添加，因为 macOS 要求它们留在 `/Applications`。系统自带的 App，以及其他要管理员权限才能移动的，也不能添加。
- **后台服务要用的东西。** 如果 launchd 的配置里写了它的路径，移走后那个服务就启动不了。
- **部分文件夹。** 直接放着 App 的文件夹藏不住，请改为添加里面的 App。文件夹里有程序正在运行时，要先退出那个程序。
- **iCloud 云盘和其他云盘里的东西。** 移出云盘，等于在云端和你的其他设备上把它删掉。
- **其他磁盘上的东西。** 跨磁盘移动只能先复制再删除，Eclipse 不做这种操作。
- **系统要用的位置。** 包括「桌面」「文稿」这类系统文件夹本身，以及资源库里的所有内容。
- **链接，以及 App 包里面的文件。**

### 数据安全吗

Eclipse 不会复制、删除或覆盖你藏的东西，只是在同一个磁盘上给它们改名换位置。App 存放数据的文件夹，Eclipse 也不会碰。

不过 Eclipse 没有加密。别人如果能用你的账户，又知道东西放在哪里，还是可以打开。

## 安装

目前没有安装包，需要自己构建。先准备好：

- Apple Silicon Mac，macOS 27 或更高
- Xcode 27 或更高
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)，可以用 `brew install xcodegen` 安装
- 一张 Apple Development 证书

然后克隆本仓库，在仓库目录里打开终端，依次做下面三步。

1. 查出你的 Team ID。下面的命令会打印证书信息，`OU` 后面的值就是 Team ID。

   ```bash
   security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
   ```

2. 在 shell 配置里加上这一行，例如 `~/.zshrc`，把 `<team id>` 换成你的 Team ID，再重新打开终端。

   ```bash
   export APP_TEAM_ID=<team id>
   ```

3. 构建 Eclipse，装到 `/Applications` 并打开。

   ```bash
   make install
   ```

以后要更新，拉取新代码再运行一次 `make install`。藏起来的东西不放在 App 里，更新后仍然藏着。

## 快速上手

| 解锁 | 添加 |
| --- | --- |
| <img src="docs/images/locked-zh-Hans.png" width="400" alt="锁定的窗口，中间是解锁按钮"> | <img src="docs/images/empty.png" width="400" alt="空窗口：虚线框里有文件夹、App 和照片，下面是添加按钮"> |

1. 点菜单栏上的 Eclipse 图标，选「打开 Eclipse」，然后解锁。
2. 把要藏的东西拖进窗口，或者按 Cmd+O 选取。
3. 双击就能打开。App 下面有绿点，说明它正在运行。
4. 想放回原处，选中后按 Cmd+Delete。如果 App 正在运行，Eclipse 会先请它退出。

中途系统会要几次权限。添加 App 之前，要在「系统设置 > 隐私与安全性 > App 管理」里打开 Eclipse。第一次添加「桌面」「文稿」「下载」里的东西时，系统也会问你是否允许。

选中的方式和访达一样。按住 Cmd 单击，或者拖出一个框，可以选中多个，再一起打开或移出。

| 快捷键 | 作用 |
| --- | --- |
| Cmd+O | 选取要添加的东西 |
| 回车或 Cmd+向下键 | 打开选中的项目 |
| 空格 | 预览文件或文件夹 |
| Cmd+Delete | 移出选中的项目 |
| 方向键 | 移动选中项 |
| Cmd+A | 全选 |
| Esc | 取消选中 |
| Cmd+加号、Cmd+减号 | 放大、缩小图标 |
| Cmd+L | 锁定窗口 |
| Cmd+Q | 关闭窗口，Eclipse 留在菜单栏 |
| Cmd+逗号 | 打开设置 |

### 使用前最好知道

**添加文件前，先把它关掉。** Eclipse 看不出文件是不是正被别的 App 编辑。如果是，那个 App 可能会在原来的位置又存出一份。照片图库这类数据库也一样。

**App 运行时是看得见的。** 这时程序坞会显示它的图标，系统也知道它在哪里。网页登录完要跳回 App，靠的就是这个。如果 App 还开着你就退出了 Eclipse，系统会一直记着它的位置，直到你下次打开 Eclipse。

**别让 App 自己搬家。** 少数 App 会要求搬到「应用程序」文件夹。同意之后，它就离开了 Eclipse，不再是隐藏的。

**有些痕迹清不掉。** App 的数据还留在 `~/Library/Application Support/<名字>` 这类地方，按名字能搜到。清理软件可能把这些数据当成残留，所以清理之前先把 App 移出来。别的 App 里的「最近打开」，以及访达的「前往 > 最近使用的文件夹」，Eclipse 也清不掉。

**访达可能列出打不开的项目。** Spotlight 的索引变成只读后，删不掉旧条目，就会这样。它在认为磁盘空间不足时会变成只读，腾出空间后也不一定恢复。运行 `mdutil -s /System/Volumes/Data` 可以检查，如果显示 `Index is read-only`，用下面的命令让 Spotlight 重新判断：

```bash
sudo killall mds; sleep 5; sudo mdutil -i on /System/Volumes/Data
```

## 常见问题

**藏起来的东西放在哪里？**
在 `~/Library/.eclipse.noindex`。每样东西有自己的文件夹，里面的 `record.plist` 记着它原来的位置。

**为什么移不出来？**
提醒里会写原因。常见的是原来的文件夹不在了、那里已经有同名的东西、App 还没退出，或者缺少权限。处理好再试一次。

**不用 Eclipse，能把东西拿回来吗？**
可以。打开 `~/Library/.eclipse.noindex`，到每样东西的文件夹里找。

- 文件和文件夹在 `Files` 里，直接拖出来。
- App 的名字是 `app.bundle`，看旁边的 `icon.png` 或 `record.plist` 就知道是哪个。把它改名为 `<名字>.app`，拖到「应用程序」。刚打开过的 App 可能在旁边的 `Applications` 文件夹里。
- 如果看到 `fresh.bundle`，说明 Eclipse 藏 App 的时候被打断了。两个都在时，把 `app.bundle` 里剩下的内容移进 `fresh.bundle`，再把 `fresh.bundle` 当作那个 App。只看到 `fresh.bundle` 时，把它当作 `app.bundle`。

## 卸载

先把东西全部移出来。留在 Eclipse 里的，删掉 App 之后仍然藏着。

1. 按 Cmd+A 全选，再按 Cmd+Delete 移出。
2. 从菜单栏图标退出 Eclipse。
3. 把 Eclipse.app 移到废纸篓。

## 开发

`Eclipse.xcodeproj` 由 `project.yml` 生成，不放进仓库。没有设置 `APP_TEAM_ID` 也能编译和测试。Xcode 读不到这个环境变量，所以需要签名的构建都用 `make`。

```bash
make hooks       # 每次提交前自动检查格式
make generate    # 生成工程
make check       # 检查格式、测试和构建
make dmg         # 打包成 build/Eclipse-<版本>.dmg，需要 Python 3
make help        # 列出全部命令
```

打包出来的 DMG 没有公证，在别人的 Mac 上会被系统拦下。

| 路径 | 内容 |
| --- | --- |
| `Packages/EclipseCore` | 隐藏、打开和移出的规则，以及单元测试 |
| `macOS` | 界面 |
| `Shared` | 图标和界面文字 |
| `DMG` | DMG 窗口的布局和背景图 |
| `docs/prd.md` | 每个功能的规则和边界情况 |

欢迎报告问题、修 bug 和补充翻译。[AGENTS.md](AGENTS.md) 写了隐藏的原理、代码在哪里，以及改完怎么测试，提交改动的要求见英文版 [CONTRIBUTING.md](CONTRIBUTING.md)。如果发现安全问题，或者 Eclipse 弄丢了东西，请按 [SECURITY.md](SECURITY.md) 报告。

## 许可证

Eclipse 采用 [MIT 许可证](LICENSE)。
