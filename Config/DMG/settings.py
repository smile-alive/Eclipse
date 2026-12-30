# dmgbuild 的设置，由 `make dmg` 使用。app 和 background 从命令行传入。
import os

app = defines["app"]  # noqa: F821

format = "ULFO"
files = [app]
symlinks = {"Applications": "/Applications"}
hide_extensions = ["Eclipse.app"]

# 同目录的 background@2x.png 会自动用于 Retina 屏。
background = defines["background"]  # noqa: F821
# 高度包含 32 点的标题栏，背景图高 400。
window_rect = ((400, 300), (660, 432))
default_view = "icon-view"
show_toolbar = False
show_sidebar = False
show_status_bar = False
show_pathbar = False
show_tab_view = False

icon_size = 128
text_size = 13
# 和背景图里的月相对齐。
icon_locations = {"Eclipse.app": (165, 182), "Applications": (495, 182)}


# 访达开着「显示隐藏文件」时会列出 .background.tiff，把窗口撑出滚动条，但始终不列出 ._ 开头的文件。
# 背景图的 alias 记录了文件编号，改名后仍能找到。这依赖默认的 HFS+，换文件系统要重新验证。
def create_hook(mount_point, options):
    os.rename(
        os.path.join(mount_point, ".background.tiff"),
        os.path.join(mount_point, "._background.tiff"),
    )
