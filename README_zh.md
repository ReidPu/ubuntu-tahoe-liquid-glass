<div align="center">

# Ubuntu Tahoe Liquid Glass

一组模块化、可复现的配置脚本，用于将 Ubuntu 26.04 LTS（GNOME 50，Wayland）的默认桌面配置为 macOS Tahoe 与液态玻璃风格。

<p>
  <img src="https://img.shields.io/badge/Ubuntu-26.04%20LTS-E95420?style=flat-square&logo=ubuntu&logoColor=white" alt="Ubuntu 26.04 LTS">
  <img src="https://img.shields.io/badge/GNOME%20Shell-50.x-4A86CF?style=flat-square&logo=gnome&logoColor=white" alt="GNOME Shell 50">
  <img src="https://img.shields.io/badge/Session-Wayland-FFBC00?style=flat-square&logo=wayland&logoColor=black" alt="Wayland">
  <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square" alt="GPL-3.0 License">
  <a href="https://github.com/ReidPu/ubuntu-tahoe-liquid-glass/stargazers"><img src="https://img.shields.io/github/stars/ReidPu/ubuntu-tahoe-liquid-glass?style=flat-square" alt="GitHub Stars"></a>
  <a href="https://github.com/ReidPu/ubuntu-tahoe-liquid-glass/issues"><img src="https://img.shields.io/github/issues/ReidPu/ubuntu-tahoe-liquid-glass?style=flat-square" alt="GitHub Issues"></a>
</p>

<p>
  <a href="README.md">English</a> | <strong>简体中文</strong>
</p>

<p>
  <a href="#动态演示">动态演示</a> •
  <a href="#效果截图">效果截图</a> •
  <a href="#核心特性">核心特性</a> •
  <a href="#快速开始">快速开始</a> •
  <a href="#模块化脚本">脚本说明</a> •
  <a href="#常用调优配方">调优配方</a> •
  <a href="#常见问题与排查">FAQ</a> •
  <a href="#卸载与回滚">卸载</a>
</p>

</div>

---

## 动态演示

| Dhruva Dock 悬停放大与神灯最小化 | 液态玻璃日历与通知中心 |
| :---: | :---: |
| <img src="assets/demos/dock.gif" alt="Dhruva Dock 演示" width="100%"> | <img src="assets/demos/notification-window.gif" alt="通知中心演示" width="100%"> |
| [观看高清 MP4](assets/Dock.mp4) | [观看高清 MP4](assets/Notification%20window.mp4) |

## 效果截图

![胶囊液态玻璃顶栏](assets/screenshots/Top%20bar.png)

| 概览与模糊壁纸 | Dhruva Dock 右键玻璃菜单与预览小窗 |
| :---: | :---: |
| ![概览与模糊壁纸](assets/screenshots/Application%20backend.png) | ![Dhruva Dock 右键玻璃菜单与预览小窗](assets/screenshots/Application%20shortcut%20window.png) |

| 快捷设置 | 桌面液态玻璃小组件 |
| :---: | :---: |
| ![快捷设置](assets/screenshots/Quick%20Settings.png) | ![桌面液态玻璃小组件](assets/screenshots/Desktop%20widgets.png) |

<details>
<summary><strong>展开更多界面截图</strong>（应用网格、GTK4 窗口、Vitals 菜单、桌面时钟、通知横幅）</summary>

<br>

| 应用网格 | MacTahoe GTK4 窗口样式 |
| :---: | :---: |
| ![应用网格](assets/screenshots/Application%20list.png) | ![MacTahoe GTK4 窗口样式](assets/screenshots/Application%20window%20%28focus%29.png) |

| 顶栏 Vitals 玻璃菜单 | 桌面液态玻璃时钟 |
| :---: | :---: |
| ![顶栏 Vitals 玻璃菜单](assets/screenshots/Menu.png) | ![桌面液态玻璃时钟](assets/screenshots/Desktop%20clock.png) |

![液态玻璃通知横幅](assets/screenshots/Message%20notification.png)

</details>

## 核心特性

- **液态玻璃界面**：整条胶囊顶栏、深色底调（`#141418`）快捷设置、磨砂日历与通知卡片、通透的桌面右键菜单、桌面玻璃时钟、桌面小组件（`weather`、`events`、`media`），以及绑定到 `Alt+Space` 的内置玻璃启动器（保留原有 `Super+Space` 输入法切换）。
- **内置本地源码补丁**（[`patches/`](patches/)）：支持幂等执行，首次修改前自动备份为 `.pre-local-patch.bak`：
  - `extraPopupGlassManager.js`：将原生 `liquid-glass` 的 GLSL `BackdropGlass` 折射玻璃接入 `Super+Space` 输入法切换器与 `Dhruva` Dock 右键菜单，插在 `bigPreviewContainer` 与 `menuContainer` 之间，悬停预览时不会截断玻璃底板。
  - `ThumbnailFrameEffect` 着色器（`WindowThumbnailBuilder.js`）：Dock 右键预览小窗按窗口在桌面上的比例缩放（最大化/全屏窗口保持 `0px` 直角，浮动窗口按比例保留微圆角），并在离屏纹理最外侧 `1` 物理像素上直接绘制抗锯齿白色边框，消除分数缩放下的缝隙。
  - `PeekManager.js`：悬停非最小化窗口时按 `buffer_rect` 1:1 对齐，仅做淡入，不出现偏移重影；最小化窗口居中显示，并裁掉 Wayland/GTK4 CSD 的透明阴影边。
- **内置 `focus-tiling-opacity@local` 扩展**（[`extensions/focus-tiling-opacity@local/`](extensions/focus-tiling-opacity@local/)）：控制窗口动态透明度（聚焦 `98%`、失焦 `82%`、最大化/全屏 `100%`），在窗口最大化或贴顶时为顶栏加上 `#1a1a1e` 纯色底衬；同时通过 `ORIGIN_USER` 级 Shell CSS 恢复 Ubuntu 原生长短横条 Activities 指示器，并将日历与通知卡片改为磨砂半透明。
- **GTK4 样式覆盖**（[`styles/tahoe-gtk4-overrides.css`](styles/tahoe-gtk4-overrides.css)）：不改动原版 `gtk-Dark.css`，只通过两行 `@import` 包装文件为深色界面补充实心微玻璃高光滑块与开关。
- **`Blur my Shell` 与 `Dhruva` Dock 配合**：`Blur my Shell` 仅开启 `overview` 与 `appfolder` 的壁纸模糊，关闭其余可能冲突的模块；`Dhruva` 以纯 Dock 模式运行，启用原生 `magic-lamp` 神灯最小化、`fluid` 悬停放大（`1.4×`）以及右侧 Ubuntu 圆圈应用网格图标。
- **安装资产独立复制**：运行时文件（`focus-tiling-opacity@local`、`tahoe-gtk4-overrides.css`、`extraPopupGlassManager.js`）均复制到用户目录，安装后删除本仓库也不会影响桌面。
- **双桌面会话与回滚**：可选配置 `Ubuntu (macOS Tahoe)` / `Ubuntu (Vanilla)` 登录会话切换（Dock 固定应用和输入法快捷键在两个会话间共享），也可通过 [`uninstall.sh`](uninstall.sh) 按首次安装前的基线备份恢复。

## 环境要求

- Ubuntu 26.04 LTS
- GNOME Shell 50.x（Wayland 会话）
- 可用网络（用于安装 APT 依赖、拉取指定 Git Commit 和 `extensions.gnome.org` 扩展）
- 普通用户身份运行（**不要**直接执行 `sudo ./install.sh`，脚本只在系统级步骤内部按需调用 `sudo`）

> 在其他 Ubuntu 或 GNOME 版本上运行时，环境预检会中止安装；如需继续，可加上 `--force`。

## 快速开始

```bash
git clone https://github.com/ReidPu/ubuntu-tahoe-liquid-glass.git
cd ubuntu-tahoe-liquid-glass
chmod +x install.sh uninstall.sh scripts/*.sh patches/patch-liquid-glass-dhruva.py session/*
./install.sh
```

常用非交互预设：

```bash
./install.sh --all         # 全量安装（全部扩展 + GDM 美化 + 双会话隔离）
./install.sh --core-only   # 仅核心 Tahoe + Liquid Glass 视觉栈（不含附加扩展、GDM、双会话）
```

### 安装参数

| 参数 | 说明 |
|---|---|
| `--all` | 非交互全量安装（全部扩展 + GDM 美化 + 双会话隔离） |
| `--core-only` | 仅安装核心 Tahoe + Liquid Glass 视觉栈（不含附加扩展、GDM、双会话） |
| `--extras <all\|curated\|none>` | 附加扩展级别（`curated` = `compiz-windows-effect` + `Vitals`） |
| `--with-gdm` / `--no-gdm` | 开启或跳过 WhiteSur GDM 登录界面美化 |
| `--gdm-wallpaper <路径>` | 自定义 GDM 登录界面壁纸 |
| `--with-dual-session` / `--no-dual-session` | 开启或跳过双桌面 Wayland 会话隔离 |
| `--keep-wallpaper` | 保留当前桌面壁纸（不自动切换为 Tahoe 暗色壁纸） |
| `-y, --yes` | 非交互使用默认选项 |
| `--force` | 跳过 Ubuntu 26.04 / GNOME 50 / Wayland 环境预检 |

## 模块化脚本

每个步骤均可单独按顺序执行：

| 脚本 | 作用 |
|---|---|
| [`scripts/00-backup.sh`](scripts/00-backup.sh) | 首次运行时备份原始配置，重复执行不会覆盖（存放于 `~/.local/share/ubuntu-tahoe-liquid-glass/backup`） |
| [`scripts/01-deps.sh`](scripts/01-deps.sh) | 安装 APT 依赖（`git`、`sassc`、`imagemagick`、`gnome-shell-extensions` 等） |
| [`scripts/02-themes-wallpapers.sh`](scripts/02-themes-wallpapers.sh) | 安装 MacTahoe GTK/Shell/图标、GTK4 样式覆盖、WhiteSur 光标与 Tahoe 5K 壁纸 |
| [`scripts/03-extensions.sh`](scripts/03-extensions.sh) | 安装锁定 SHA 的 `liquid-glass`、`dhruva`、内置 `focus-tiling-opacity@local`、`blur-my-shell` 与可选扩展 |
| [`scripts/04-patches-and-config.sh`](scripts/04-patches-and-config.sh) | 应用本地补丁并写入预调的 `dconf` 配置（保留用户 Dock 固定应用与输入法快捷键） |
| [`scripts/05-gdm-theme.sh`](scripts/05-gdm-theme.sh) | 美化 GDM 登录界面（自动备份并校验 `gresource`，失败自动回滚） |
| [`scripts/06-dual-session.sh`](scripts/06-dual-session.sh) | 通过 `dpkg-divert` 配置隔离的 `Ubuntu (macOS Tahoe)` / `Ubuntu (Vanilla)` Wayland 会话 |

## 锁定的上游版本

| 组件 | 仓库 | 锁定 Commit SHA |
|---|---|---|
| MacTahoe GTK 主题 | [vinceliuice/MacTahoe-gtk-theme](https://github.com/vinceliuice/MacTahoe-gtk-theme) | `1e45e19f510edb8cde18fa84d6cd5319f60b086b` |
| MacTahoe 图标主题 | [vinceliuice/MacTahoe-icon-theme](https://github.com/vinceliuice/MacTahoe-icon-theme) | `839848b9a8a38a92a6936e30c4abe35cc6f2546d` |
| WhiteSur 光标 | [vinceliuice/WhiteSur-cursors](https://github.com/vinceliuice/WhiteSur-cursors) | `e190baf618ed95ee217d2fd45589bd309b37672b` |
| WhiteSur GTK 主题（GDM） | [vinceliuice/WhiteSur-gtk-theme](https://github.com/vinceliuice/WhiteSur-gtk-theme) | `d5782652d412137e26fb8ff55b55a5572e4c6995` |
| Tahoe 5K 壁纸 | [kayozxo/GNOME-macOS-Tahoe](https://github.com/kayozxo/GNOME-macOS-Tahoe) | `6eb17c244fdefb02e81e77128ac5f1be1bb162ee` |
| Liquid Glass | [ryohsuke1231/liquid-glass](https://github.com/ryohsuke1231/liquid-glass) | `daece891f125dc8c0a5a13155f7ac3e0880b16fe` |
| Dhruva Dock | [narkagni/dhruva](https://github.com/narkagni/dhruva) | `74b298dc37bdff5da2b7d29a96695d247bd244b9` |

> 提示：建议在 GNOME Extensions 中关闭 `liquid-glass` 与 `dhruva` 的自动更新，以免上游更新覆盖锁定版本和本地补丁。

## 常用调优配方

安装完成后请**注销并重新登录一次**，让 GNOME Shell 50 加载新的 ES 模块和着色器。如果启用了双会话，在登录界面右下角齿轮中选择 Ubuntu (macOS Tahoe)。

- **更换桌面壁纸**：打开 **设置 → 外观 → 背景**（`Tahoe` 壁纸已注册到系统列表，也可直接添加任意自定义图片）。
- **更换 GDM 登录壁纸**：
  ```bash
  ./scripts/05-gdm-theme.sh --gdm-wallpaper /path/to/wallpaper.jpg
  ```
- **切换模糊算法**（高刷屏如需更低负载可改用 Dual Kawase）：
  ```bash
  dconf write /org/gnome/shell/extensions/liquid-glass/blur-method 1   # 0=Gaussian, 1=Dual Kawase
  ```
- **调整 Dock 悬停放大与隐藏模式**：
  ```bash
  dconf write /org/gnome/shell/extensions/dhruva/hover-zoom-factor 1.15
  dconf write /org/gnome/shell/extensions/dhruva/hide-mode "'none'"    # 'intelligent' | 'none' | 'always'
  ```
- **开关桌面时钟 / 小组件 / 内置启动器**：
  ```bash
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-glass-clock false
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-desktop-widgets false
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-launcher false
  ```
- **设置天气城市**：打开 **Liquid Glass 扩展设置 → Desktop Widgets → Weather**。
- **检查或重打本地补丁**：
  ```bash
  python3 ./patches/patch-liquid-glass-dhruva.py --check
  python3 ./patches/patch-liquid-glass-dhruva.py
  ```

## 常见问题与排查

<details>
<summary><strong>为什么运行完 install.sh 后需要注销并重新登录？</strong></summary>

GNOME Shell 50（Wayland）会缓存已加载的 ES 模块，且不支持直接重启 Shell（`Alt+F2` → `r`）。注销重登一次才能重新加载 `liquid-glass`、`dhruva`、`focus-tiling-opacity@local` 及自定义着色器。
</details>

<details>
<summary><strong>如果扩展更新后本地补丁失效了怎么办？</strong></summary>

`extensions.gnome.org` 的自动更新会覆盖 `liquid-glass` 与 `dhruva` 的锁定源码目录。建议关闭这两个扩展的自动更新；若已被覆盖，重新运行 `./scripts/03-extensions.sh` 与 `./scripts/04-patches-and-config.sh` 即可恢复。
</details>

<details>
<summary><strong>如何在 macOS Tahoe 与原版 Ubuntu 会话之间切换？</strong></summary>

若启用了双会话，在 GDM 登录界面点击右下角齿轮即可选择 **Ubuntu (macOS Tahoe)** 或 **Ubuntu (Vanilla)**。主题、扩展、壁纸与 `gtk-4.0` 会自动隔离切换，而 Dock 固定应用与键盘快捷键保持共享。
</details>

<details>
<summary><strong>部分 Snap 应用缺少窗口按钮或主题异常怎么办？</strong></summary>

将该 Snap 应用的 `.desktop` 复制到 `~/.local/share/applications/`，在 `Exec=` 行前加上 `env GTK_THEME=Yaru-dark`（原生 Wayland）或强制走 XWayland（`env -u WAYLAND_DISPLAY GDK_BACKEND=x11`），然后执行 `update-desktop-database ~/.local/share/applications`。
</details>

<details>
<summary><strong>如何排查 GNOME Shell 报错日志？</strong></summary>

```bash
journalctl --user -b -u org.gnome.Shell@wayland.service --no-pager | grep -iE "JS ERROR|Exception|CSS error"
```
</details>

## 卸载与回滚

```bash
./uninstall.sh
```

可选参数：`--yes`（跳过确认提示）、`--keep-themes`（保留已下载的主题/图标/光标目录）。

卸载完成后注销并重新登录，脚本会从 `~/.local/share/ubuntu-tahoe-liquid-glass/backup/` 恢复安装前的 `dconf`、`~/.config/gtk-4.0`、壁纸、GDM `gresource`、原版 `ubuntu.desktop` 会话和原有扩展。

## 致谢与协议

感谢以下上游开源项目作者：
- [vinceliuice](https://github.com/vinceliuice)：`MacTahoe-gtk-theme`、`MacTahoe-icon-theme`、`WhiteSur-cursors`、`WhiteSur-gtk-theme`
- [kayozxo](https://github.com/kayozxo)：`GNOME-macOS-Tahoe` 壁纸
- [ryohsuke1231](https://github.com/ryohsuke1231)：`liquid-glass`
- [narkagni](https://github.com/narkagni)：`dhruva`
- [aunetx](https://github.com/aunetx)：`blur-my-shell`

本项目采用 GNU General Public License v3.0 协议开源，详见 [LICENSE](LICENSE)。上游组件遵循各自原有许可协议。
