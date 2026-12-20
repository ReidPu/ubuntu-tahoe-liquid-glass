<div align="center">

# Ubuntu Tahoe Liquid Glass

面向 Ubuntu 26.04 LTS（GNOME 50，Wayland）的 macOS Tahoe + 液态玻璃配置方案：整合上游主题与扩展，并通过源码补丁、配套扩展和会话隔离解决多扩展冲突、视觉割裂与分数缩放错位问题。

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
  <a href="#解决了什么问题">解决的问题</a> •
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

## 解决了什么问题

本项目基于 `MacTahoe`、`liquid-glass`、`dhruva`、`blur-my-shell` 等上游开源项目，但直接组合它们在 Ubuntu 26.04（GNOME 50，Wayland）上会出现渲染冲突、局部视觉割裂、分数缩放错位以及难以回退等问题。下面列出本仓库额外编写的源码补丁、配套扩展与脚本具体解决了哪些问题：

- **多扩展模糊叠加与 Dock 冲突**（[`scripts/03-extensions.sh`](scripts/03-extensions.sh)、[`scripts/04-patches-and-config.sh`](scripts/04-patches-and-config.sh)）：`liquid-glass`、`Blur my Shell`、`Dhruva` 与 Ubuntu 默认 Dock 同时启用时容易互相抢占面板与模糊层。脚本按职责拆分：`Blur my Shell` 仅开启 `overview` 与 `appfolder` 的壁纸模糊，关闭其余冲突模块；`Dhruva` 以纯 Dock 模式运行，启用原生 `magic-lamp` 神灯最小化、`fluid` 悬停放大（`1.2×`）及右侧 Ubuntu 圆圈应用网格图标；`liquid-glass` 负责胶囊顶栏、桌面玻璃时钟、桌面小组件（`weather`、`events`、`media`）与绑定到 `Alt+Space` 的内置玻璃启动器（保留原有 `Super+Space` 输入法切换）。
- **胶囊顶栏在最大化时的割裂感与顶栏/Vitals 反色闪烁**（[`extensions/focus-tiling-opacity@local/`](extensions/focus-tiling-opacity@local/)）：窗口最大化或贴顶时，圆角胶囊顶栏四角会露出下方内容，而 `liquid-glass` 的自适应反色会与 `Vitals` 传感器周期刷新样式冲突导致闪烁。配套扩展在窗口最大化或贴顶时于顶栏下方挂载 `#1a1a1e` 纯色底衬，并将顶栏与快捷设置改为深色底调（`#141418`）固定白字；同时管理窗口动态透明度（聚焦 `98%`、失焦 `82%`、最大化/全屏 `100%`）。
- **输入法切换器、Dock 右键菜单、Alt+Tab 标题与系统弹窗仍是实心黑块**（[`patches/extraPopupGlassManager.js`](patches/extraPopupGlassManager.js)）：上游 `liquid-glass` 未覆盖 `Super+Space` 切换弹窗、`Dhruva` 右键菜单、`CoverflowAltTab`（`Alt+Tab`）窗口标题胶囊以及登出/关机/认证等系统弹窗，视觉上与快捷设置和桌面菜单脱节。该模块将原生 GLSL `BackdropGlass` 折射玻璃接入这些弹窗与标题胶囊，并精确插在 `bigPreviewContainer` 与 `menuContainer` 之间（`CoverflowAltTab` 中位于窗口预览上方、标题文字下方；系统弹窗中位于 `Lightbox` 遮罩上方、对话卡片下方），悬停预览窗口时不会截断玻璃底板。
- **Wayland 分数缩放下 Dock 预览小窗边框缝隙与悬停重影**（[`patches/patch-liquid-glass-dhruva.py`](patches/patch-liquid-glass-dhruva.py)）：在 Wayland 分数缩放下，CSS 边框与 `St.Widget` 矩形裁剪会在预览小窗圆角边缘产生缝隙，悬停预览也容易偏移重影。补丁在 `WindowThumbnailBuilder.js` 中注入 `ThumbnailFrameEffect` 着色器，使预览小窗按桌面窗口真实比例缩放（最大化/全屏保持 `0px` 直角，浮动窗口等比微圆角），并直接在离屏纹理最外侧 `1` 物理像素上叠加抗锯齿白色边框；同时修改 `PeekManager.js`，非最小化窗口按 `buffer_rect` 1:1 淡入无重影，最小化窗口居中显示并裁掉 Wayland/GTK4 CSD 透明阴影边。
- **日历/通知卡片大块死黑，且手改原版主题文件难维护**（[`extensions/focus-tiling-opacity@local/stylesheet.css`](extensions/focus-tiling-opacity@local/stylesheet.css)、[`styles/tahoe-gtk4-overrides.css`](styles/tahoe-gtk4-overrides.css)）：直接修改主题文件容易在更新时被覆盖，原版卡片在液态玻璃下也显得突兀。改为在 `ORIGIN_USER` 级 Shell CSS 中恢复 Ubuntu 原生长短横条 Activities 指示器，并将日历与通知卡片改为磨砂半透明，同时隐藏堆叠通知下层穿透的应用图标；GTK4 侧不改动原版 `gtk-Dark.css`，仅通过两行 `@import` 包装文件补充深色界面的实心微玻璃高光滑块与开关。
- **上游变动导致复现失败、软链接耦合导致删库即崩**：直接拉取上游默认分支在 GNOME 50 上容易遇到回归，而软链接安装会导致删除仓库后桌面样式和扩展失效。脚本将全部 7 个上游仓库锁定到验证过的 40 位 Commit SHA，补丁支持幂等执行（首次修改生成 `.pre-local-patch.bak` 备份并提供 `--check` 校验），且所有运行时资产均复制到用户目录，安装后删除本仓库不影响桌面。
- **美化后难以回退、缺少原版桌面切换通道**（[`uninstall.sh`](uninstall.sh)、[`session/ubuntu-profile-switch`](session/ubuntu-profile-switch)）：脚本首次运行时创建基线备份，可通过 `uninstall.sh` 按备份恢复；同时可选基于 `dpkg-divert` 配置隔离的 `Ubuntu (macOS Tahoe)` / `Ubuntu (Vanilla)` 双桌面 Wayland 会话，切换主题、扩展、壁纸与 `gtk-4.0` 的同时保留 Dock 固定应用和输入法快捷键共享。

## 环境要求

- Ubuntu 26.04 LTS
- GNOME Shell 50.x（Wayland 会话）
- 可用网络（用于安装 APT 依赖、拉取指定 Git Commit 和 `extensions.gnome.org` 扩展）
- 普通用户身份运行（**不要**直接执行 `sudo ./install.sh`，脚本只在系统级步骤内部按需调用 `sudo`）

> 在其他 Ubuntu 或 GNOME 版本上运行时，环境预检会中止安装；如需继续，可加上 `--force`。

### 不同设备上的预期差异

除脚本覆盖的配置外，在其它电脑上运行仍可能遇到以下 4 类客观差异：

- **网络波动**：安装需访问 `github.com`（7 个仓库）和 `extensions.gnome.org`（最多 8 个扩展）。直连超时时，可选 EGO 扩展会给出警告并跳过，重跑 `./install.sh` 可复用本地缓存续装。
- **屏幕分辨率与缩放**：默认 `glass-clock-size=240` 与 Dock `icon-size=38` 基于 `2.5K / 133%` 屏调校；在 `1080p / 100%` 屏上桌面时钟或 Dock 可能偏大，可按[常用调优配方](#常用调优配方)调小。
- **虚拟机或弱核显性能**：默认高斯模糊（`blur-method=0`）在虚拟机或较老核显上可能掉帧，可在[常用调优配方](#常用调优配方)中切为 Dual Kawase（`blur-method 1`）。
- **EGO 扩展版本浮动**：7 个 GitHub 仓库已锁定 40 位 Commit SHA，但 `blur-my-shell`、`Vitals`、`tasks-in-panel`、`tilingshell`、`CoverflowAltTab` 从 `extensions.gnome.org` 拉取当前最新版；若上游后续新增默认控件或选项，细微表现可能变化（追求最稳可用 `--core-only`）。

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
- **适配 1080p / 100% 屏幕尺寸**（调小桌面时钟与 Dock 图标）：
  ```bash
  dconf write /org/gnome/shell/extensions/liquid-glass/glass-clock-size 180
  dconf write /org/gnome/shell/extensions/dhruva/icon-size 34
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
