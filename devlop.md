# DataViewer 开发注意事项

给继任开发者：本仓库是桌面客户端，不是完整系统。动手前先读本文，再读 [README.md](README.md) 和 [SECURITY.md](SECURITY.md)。

## 仓库边界

- 本仓库只包含开源客户端（PyQt6 悬浮窗）。
- 行情服务端、数据源凭据、缓存和部署配置**不在本仓库**。客户端请求的地址写死在 `client/stock_overlay.py`：

  ```text
  https://stock.xdof.top/api/quotes
  ```

- 不要把 Token、密钥、个人自选股、本机绝对路径、`.venv`、`build/`、`dist/` 提交进 Git。
- 安全问题不要发公开 Issue，按 `SECURITY.md` 走 GitHub Security Advisories。

## 本地怎么跑

推荐 Python 3.10（Ubuntu 系统自带即可）。CI 里 Linux 打包也是 3.10；Windows / macOS 打包用 3.13。

### Ubuntu（当前主力开发环境）

```bash
cd /path/to/DataViewer
./start.sh
```

`start.sh` 会：

1. 检查 `.venv` 里的 Python **能不能真正跑起来**（不只看文件在不在）。
2. 失效则删掉旧环境，优先用 `/usr/bin/python3` 重建，并安装 `requirements.txt`。
3. `cd client` 后再启动 `main.py`，保证 `config.json` 和图标相对路径正确。

也可以：

```bash
cd client
../.venv/bin/python main.py
```

不要直接在项目根目录跑 `python client/main.py`，工作目录不对时配置和图标会找不到。

### 双击启动

- 源码目录里的 `DataViewer.desktop` 以及桌面上的同名快捷方式，都是调用 `start.sh`。
- 这个 `.desktop` 里目前写死了本机绝对路径。换机器或换目录后必须改 `Exec`、`Path`、`Icon`。
- GNOME 第一次双击可能提示未信任：图标上右键选择「允许启动」。
- 系统里如果还装着旧的 `.deb`（`/opt/dataviewer`），应用菜单可能出现两个 DataViewer。用户目录 `~/.local/share/applications/dataviewer.desktop` 会覆盖系统菜单项。

### Windows / macOS

按 README 建 venv 后：

```text
cd client
python main.py
```

## 必须避开的环境坑

1. **不要用 Conda 的 python 建 `.venv`。**  
   Conda 会把 `.venv/bin/python3` 做成指向 Conda 安装目录的符号链接。Conda 一换路径（例如 miniconda3 换成 miniforge3），venv 立刻坏掉，再在残留目录上执行 `python -m venv` 会报：

   ```text
   Error: [Errno 2] No such file or directory: '.../.venv/bin/python3'
   ```

   `start.sh` 已经按「解释器不可用就删掉重建」处理。手动重建时也要先 `rm -rf .venv`。

2. **Linux 上 PyQt6 有上限。**  
   `requirements.txt` 里是 `PyQt6>=6.5.0,<6.10`。不要随便放开上限，也不要用过新的发行版 Python（例如 3.14）硬上。

3. **Wayland 下全局快捷键不稳定。**  
   Linux 快捷键靠 `pynput`（X11）。Wayland 会话能否用，取决于桌面环境的 XWayland。改快捷键逻辑时要在 Xorg 和 Wayland 都看一眼。

4. **macOS 不要走 pynput。**  
   近年 macOS 上 pynput 会在 TSM API 崩溃。快捷键必须用 AppKit（见 `client/event_handlers.py` 的 `_start_macos_hotkey_listener`）。

## 代码从哪读起

启动链：

```text
client/main.py
  → 免责声明 disclaimer_dialog.py
  → 读配置 config_loader.py
  → 创建悬浮窗 stock_overlay.py
      ├─ 托盘 / 定时刷新 / 向服务端拉行情
      ├─ 事件与快捷键 event_handlers.py
      ├─ 自选股对话框 config_dialog.py
      └─ 后台请求 stock_client.py
```

| 文件 | 职责 |
| --- | --- |
| `client/main.py` | 入口。`setQuitOnLastWindowClosed(False)`，关悬浮窗不会退出，进程驻留托盘。 |
| `client/stock_overlay.py` | 悬浮窗、托盘、刷新、显示模式。服务端地址和超时在这里。 |
| `client/stock_client.py` | `POST /api/quotes`，请求体 `{"codes": ["600580.SH", ...]}`。 |
| `client/config_loader.py` | 配置路径、股票代码补全 `.SH` / `.SZ`、交易时段判断。 |
| `client/event_handlers.py` | 拖动、右键菜单、全局快捷键。按住显示、松开隐藏。 |
| `client/config_dialog.py` | 自选股增删改排序，保存走 `save_config`。 |
| `client/icon_utils.py` | 图标相对 `client/` 或打包后的 `_MEIPASS` 加载。 |
| `client/styles.py` | 颜色 / 样式解析。 |
| `client/disclaimer_dialog.py` | 首次同意后写入 Qt `QSettings`，拒绝则退出且不落盘。 |

交互约定（改 UI 时不要打破）：

- 启动后默认隐藏悬浮窗，只留托盘。
- 默认快捷键 `Ctrl+F3`：按下显示，松开隐藏。
- 托盘双击：显示 / 隐藏。
- 悬浮窗双击：透明度在 1.0 和 0.3 之间切换。
- 非交易时段（含周末）会停刷新，并把文字改成「非活跃」颜色；**第一次启动仍会拉一次行情**。
- 不要在快捷键启动成功时 `print` 到终端（避免双击启动或终端里刷 `Hotkey enabled: ctrl+f3`）。

## 配置存在哪

源码运行和打包运行不是同一个目录。

| 场景 | 配置文件 |
| --- | --- |
| 源码运行 | `client/config.json` |
| Linux `.deb` | `~/.config/DataViewer/config.json` |
| macOS `.app` | `~/Library/Application Support/DataViewer/config.json` |
| Windows 打包 | 可执行文件同目录的 `config.json` |

免责声明不在 json 里，而在 Qt 组织名 / 应用名：

```text
OrganizationName = RealDataView
ApplicationName  = DataViewer
key              = legal/disclaimer_accepted
```

改这两名字会导致用户被再次弹出免责声明。

`client/config.json` 会被 PyInstaller 打进安装包，当作新用户的默认自选股。因此：

- 日常调自己的股票，用界面改，不要把个人列表提交上去。
- 仓库里的默认列表应保持通用示例，而不是某个人的持仓。

股票代码规范：六位数字会按开头自动补交易所后缀（`60/68/...` → `.SH`，`00/30/...` → `.SZ`）。接口和界面都按 `600580.SH` 这种格式工作。

## 图标

- 托盘 / 桌面图标：`client/icons/tray.png`。
- macOS 菜单栏会把它当成模板图标，只保留透明轮廓，颜色由系统决定；不要换成没有透明通道的图。
- `apply.svg` / `save.svg` 只给配置对话框按钮用。
- 换 `tray.png` 后必须完全退出再启动。若同时改了桌面快捷方式，可能还要刷新图标缓存或重新登录会话。
- 打包脚本会把 `tray.png` 复制为 Linux 应用图标 `dataviewer.png`。只换源码里的 png、不重新打包，已安装的 `.deb` 图标不会变。

## 依赖和打包

依赖集中在 `requirements.txt`。运行时真正需要的是 PyQt6、pypinyin、pynput、requests；`pyinstaller` 只给发版用。

本地 / CI 打包：

```text
Windows:  .\build-client.ps1
macOS:    ./build-client-macos.sh          # 必须在对应架构的 macOS 上
Linux:    VERSION=1.2.0 ./build-client-linux.sh
```

Linux 产物：

```text
dist/DataViewer_<version>_<arch>.deb
```

安装后命令是 `dataviewer`，桌面文件来自 `packaging/linux/dataviewer.desktop`（`Exec=dataviewer`），和源码目录里带绝对路径的 `DataViewer.desktop` 不是同一份。

发版：打并发布形如 `v1.2.0` 的 GitHub Release，工作流 `.github/workflows/release-deb.yml` 会构建：

- `DataViewer-Windows-x64.zip`
- `DataViewer-macOS-arm64.zip`
- `DataViewer-macOS-x86_64.zip`
- `DataViewer_<version>_amd64.deb`

补包：Actions → Build All Platform Release → Run workflow，填已有 tag。重复上传会覆盖同名资产。

macOS 构建产物目前不签名、不公证。改打包逻辑时不要幻想它能直接过 Gatekeeper。

`client/RealDataViewClient.spec` 里 Linux / Windows 需要把 pynput 的平台 hiddenimports 带上，漏了打包后快捷键会静默失效。

## 改代码时的检查清单

1. 先在 Ubuntu 源码模式用 `./start.sh` 跑通：免责声明、托盘、快捷键、自选股保存、交易时段内外各看一次。
2. 用 `python -m compileall client` 做最低限度语法检查（仓库没有测试套件）。
3. 如果动了配置字段，同时改 `config_loader.default_config()`、`client/config.json` 和配置对话框。
4. 如果动了服务端协议，客户端目前是 `POST /api/quotes` + `codes` 数组；服务端不在本仓库，不要假设能在这里改后端。
5. 提交前看 `git status`：不要带上 `.venv`、个人 `config.json` 差异、本机 `DataViewer.desktop` 路径（除非你明确知道要更新默认启动方式）。
6. 提交信息跟现有仓库一样，用简短英文说明为什么改。

## 常见故障

| 现象 | 先查 |
| --- | --- |
| `./start.sh` 报 `.venv/bin/python3` 不存在 | 旧 venv 指向已卸载的 Conda。删 `.venv` 再跑，或确认没用 Conda python。 |
| 启动后什么窗口都没有 | 正常。看托盘；`Ctrl+F3` 按住才显示。 |
| 没有行情 / 一直报错 | 本机能否访问 `https://stock.xdof.top`。服务端不在本仓库。 |
| 快捷键没反应 | Wayland？托盘菜单里热键是否启用？macOS 是否误用了 pynput？ |
| 改了图标没变化 | 进程没退干净；或桌面 / 应用菜单缓存的是另一份 `.desktop`。 |
| 自选股保存了，下次源码运行却变回旧列表 | 看是不是在改 `~/.config/DataViewer/config.json`（安装版），而源码读的是 `client/config.json`。 |

## 法律与产品口径

界面展示的行情只供学习、研究、参考，不是投资建议。免责声明文案在 `disclaimer_dialog.py`，改功能时不要绕过首次确认，也不要在用户点「不同意」后仍然启动主界面。
