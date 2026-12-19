<div align="center">

<h1>ET-ProComClient</h1>

<p><strong>跨平台 EasyTier 极简桌面客户端</strong></p>

<p>
  基于 Flutter 与 Material You 打造，原生支持 <strong>Windows</strong>、<strong>Linux</strong>、<strong>macOS</strong>。<br/>
  集 <strong>EasyTier 社区版</strong>、<strong>EasyTier Pro 版</strong> 与 <strong>陶瓦联机（Terracotta / Scaffolding 协议）</strong> 三模式于一体，一键互斥切换，常驻系统托盘。
</p>

<p>
  <a href="https://github.com/lemonorangeapple/ET-ProComClient/actions/workflows/build-cross-platform.yml">
    <img src="https://github.com/lemonorangeapple/ET-ProComClient/actions/workflows/build-cross-platform.yml/badge.svg" alt="Cross-Platform Build" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20macOS-4F46E5" alt="Platform" />
  <img src="https://img.shields.io/badge/Design-Material%20You%20(M3)-10B981" alt="Material You" />
  <img src="https://img.shields.io/badge/EasyTier-v2.6.4-EA580C" alt="EasyTier" />
</p>

<p>
  <a href="#界面预览">界面预览</a> ·
  <a href="#核心特性">核心特性</a> ·
  <a href="#架构总览">架构总览</a> ·
  <a href="#平台支持与内核矩阵">平台矩阵</a> ·
  <a href="#快速开始与本地构建">本地构建</a> ·
  <a href="#安全与隐私设计">安全与隐私</a>
</p>

</div>

---

## 项目简介

**ET-ProComClient** 是一款面向桌面端用户的轻量级组网与游戏联机客户端，聚焦于「**单网络、零心智负担、即开即用**」的交互体验。

传统组网工具往往需要维护复杂配置文件或多套客户端，而 ET-ProComClient 在紧凑的 `450 x 700` 桌面小窗内，将 **自建/自定义社区网络**、**Pro 控制台托管网络** 与 **Minecraft 陶瓦联机房间** 整合为三大互斥模式，并保留完整的二级高级参数页面、节点延迟监控与脱敏运行日志。

---

## 界面预览

### 主界面与模式切换

<table align="center">
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/01_community_connected.png" alt="社区版已连接" width="260" /><br/>
      <strong>社区版（已连接）</strong><br/>
      <sub>自填网络名 / 密码 / Peer URI，无内置公共节点</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/02_pro_device_login.png" alt="Pro 版设备码登录" width="260" /><br/>
      <strong>Pro 版 OAuth 登录</strong><br/>
      <sub>官方控制台设备码授权与工作区选择</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/03_pro_connected.png" alt="Pro 版已连接" width="260" /><br/>
      <strong>Pro 版（已连接）</strong><br/>
      <sub>自动注册凭据，切换网络自动卸载旧节点</sub>
    </td>
  </tr>
</table>

### 高级设置、节点监控与深色模式

<table align="center">
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/04_advanced_settings_community.png" alt="社区版高级设置" width="260" /><br/>
      <strong>社区版高级设置</strong><br/>
      <sub>路由、KCP/QUIC/FEC、加密与命令预览</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/05_advanced_settings_system.png" alt="内核与系统设置" width="260" /><br/>
      <strong>内核与系统设置</strong><br/>
      <sub>跨平台镜像下载、自定义路径与权限状态</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/08_dark_mode.png" alt="深色模式" width="260" /><br/>
      <strong>Material You 深色模式</strong><br/>
      <sub>随当前模式动态生成种子色与 tonal surface</sub>
    </td>
  </tr>
  <tr>
    <td align="center" colspan="3">
      <table align="center">
        <tr>
          <td align="center" width="50%">
            <img src="docs/screenshots/06_peers_detail.png" alt="节点与连接详情" width="300" /><br/>
            <strong>节点与连接详情</strong><br/>
            <sub>实时虚拟 IP、RTT 延迟、直连/中继链路与流量速率</sub>
          </td>
          <td align="center" width="50%">
            <img src="docs/screenshots/07_logs_viewer.png" alt="运行日志" width="300" /><br/>
            <strong>脱敏实时运行日志</strong><br/>
            <sub>按级别筛选、关键字检索、密钥自动脱敏与一键复制</sub>
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>

> 注：以上截图为客户端界面示意快照；最新版本已完成 **Material You（M3 Expressive）** 动态色彩升级、流畅过渡动效与跨平台桌面端适配。

---

## 核心特性

### 1. 三模式一键互斥切换

客户端在同一时间仅运行一个受控的 EasyTier 内核实例，避免端口冲突、虚拟网卡争抢与路由污染。

| 模式 | 适用场景 | 核心能力 | 公共节点策略 |
| :--- | :--- | :--- | :--- |
| **社区版** | 个人自建 / 私有组网 | 自定义网络名、密码、Peer URI、DHCP / 静态 IPv4、主机名及全量高级参数 | **不内置任何公共节点**，完全由用户自行指定 |
| **Pro 版** | 官方控制台托管网络 | 支持 `api.console.easytier.net` OAuth 设备码登录、工作区与单网络选择、Bootstrap Token 直连备选 | 由 Pro 控制台自动下发配置 |
| **陶瓦联机** | Minecraft 局域网联机 | 兼容 `burningtnt/Terracotta`（HMCL / PCL2 / ZalithLauncher2）Scaffolding 协议、`U/XXXX-XXXX-XXXX-XXXX` 房间码、存档扫描与自动广播、端口转发与心跳 | **内置并与 HMCL 启动器统一**，收进高级设置且锁定不可修改 |

### 2. Material You 设计与流畅动效

- **动态色彩系统**：基于 `ColorScheme.fromSeed` 为三大模式分配独立种子色（社区版 `#10B981`、Pro 版 `#4F46E5`、陶瓦联机 `#EA580C`），全局遵循 M3 `tonalSpot` 层次体系，原生支持浅色 / 深色 / 跟随系统。
- **有限时长 M3 动效**：集成 `AppMotion` 动效原语（模式切换 `AnimatedSwitcher` + `AnimatedSize`、连接按钮弹性按压、卡片错峰入场、状态指示灯脉冲与平滑数值过渡），无无限阻塞测试的常驻动画。
- **紧凑桌面布局**：默认 `450 x 700` 小窗，针对小尺寸桌面视口优化排版，无文本溢出与控件挤压。

### 3. 跨平台内核托管与权限管理

- **自动匹配发行包**：依据当前 OS 与 CPU 架构自动下载官方 EasyTier 内核压缩包，内置 **Gitee -> `ghfast.top` -> GitHub** 三级自动回退通道与 zip-slip 安全校验解压。
- **Unix 自动赋权**：Linux 与 macOS 解压后自动对 `easytier-core` 与 `easytier-cli` 执行 `chmod +x`。
- **自定义内核路径**：支持在高级设置中切换为本地自定义二进制路径；非 Windows 平台文件选择器不限制 `.exe` 后缀。
- **差异化权限策略**：
  - **Windows**：清单默认配置 `requireAdministrator` 以确保 WinTUN 虚拟网卡正常创建，提供运行时提权检测与 PowerShell `RunAs` 重启。
  - **Linux**：支持通过 `id -u` 检测权限与 `pkexec env` 图形会话提权；亦可通过 `setcap` 免 root 创建 TUN（未提权时仅记录告警而不硬拦截）。
  - **macOS**：支持 `osascript` 管理员提权以使用 `utun`，且已关闭 App Sandbox 以允许执行外部内核与网络转发。

### 4. 系统托盘常驻与安全退出

- Windows 使用 `.ico` 托盘图标，Linux / macOS 使用高清抗锯齿 `.png` 托盘图标（空闲 / 社区版 / Pro 版 / 陶瓦联机四态区分）。
- 支持关闭最小化到托盘、启动隐藏到托盘、左键唤回窗口、右键快速连接 / 断开 / 切换模式 / 退出；退出时自动清理内核子进程与端口转发资源。
- macOS `AppDelegate` 已配置关闭窗口后保持后台常驻。

---

## 架构总览

```mermaid
flowchart TD
    UI["Flutter Material You UI\n(HomePage / AdvancedSettings / Peers / Logs)"]
    Motion["AppTheme & AppMotion\n(M3 动态配色与有限动效)"]
    Ctrl["AppController\n(单网络状态机 / 操作队列 / 模式互斥切换)"]

    subgraph Services["核心服务层 (lib/src/services/)"]
        Bin["CoreBinaryManager\n(OS/架构识别 · 镜像下载 · 安全解压 · chmod +x)"]
        Proc["CoreProcessRunner\n(easytier-core 生命周期与日志捕获)"]
        Poll["CoreStatusPoller\n(RPC 状态轮询 · 速率计算 · 节点解析)"]
        Pro["ProConsoleClient\n(OAuth 设备码 · Token 刷新 · 节点注册)"]
        TC["TerracottaScaffoldingService\n(Scaffolding 协议 · LAN 扫描广播 · HMCL 节点同步)"]
        Tray["DesktopTrayService\n(Windows .ico / Unix .png 托盘常驻)"]
        Store["SettingsStore\n(本地配置持久化 · Machine ID)"]
    end

    Core["EasyTier Core\n(easytier-core / easytier-cli)"]

    UI --> Motion
    UI --> Ctrl
    Ctrl --> Bin
    Ctrl --> Proc
    Ctrl --> Poll
    Ctrl --> Pro
    Ctrl --> TC
    Ctrl --> Tray
    Ctrl --> Store
    Proc --> Core
    Poll --> Core
```

---

## 平台支持与内核矩阵

| 操作系统 | CPU 架构 | 官方内核发行包 | 虚拟网卡 | 托盘图标 | 提权方式 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Windows | x64 | `easytier-windows-x86_64-<ver>.zip` | `WinTUN` | `.ico` | UAC 清单 / `RunAs` |
| Windows | ARM64 | `easytier-windows-arm64-<ver>.zip` | `WinTUN` | `.ico` | UAC 清单 / `RunAs` |
| Linux | x86_64 | `easytier-linux-x86_64-<ver>.zip` | `TUN` | `.png` | `pkexec env` 或 `setcap` |
| Linux | ARM64 | `easytier-linux-aarch64-<ver>.zip` | `TUN` | `.png` | `pkexec env` 或 `setcap` |
| macOS | Intel | `easytier-macos-x86_64-<ver>.zip` | `utun` | `.png` | `osascript` |
| macOS | Apple Silicon | `easytier-macos-aarch64-<ver>.zip` | `utun` | `.png` | `osascript` |

---

## 快速开始与本地构建

### 环境要求

- Flutter `stable`（当前验证版本：`Flutter 3.50.0` / `Dart 3.14.0`）
- 对应平台桌面端编译工具链

### Windows（x64 / ARM64）

安装 Visual Studio 2022 并勾选「使用 C++ 的桌面开发」工作负载后执行：

```powershell
flutter pub get
dart analyze
flutter test
flutter build windows --release
```

产物位置：`build\windows\x64\runner\Release\`

### Linux（x86_64 / ARM64）

安装 GTK 3 与 Ayatana AppIndicator 开发依赖后执行：

```bash
sudo apt-get update
sudo apt-get install -y \
  clang cmake ninja-build pkg-config \
  libgtk-3-dev libayatana-appindicator3-dev

flutter pub get
dart analyze
flutter test
flutter build linux --release
```

产物位置：`build/linux/x64/release/bundle/`

如需在 Linux 上免 `sudo` 运行社区版 / Pro 版 TUN 模式，可对内核二进制执行：

```bash
sudo setcap cap_net_admin,cap_net_raw+ep /path/to/easytier-core
```

### macOS（Apple Silicon / Intel）

安装 Xcode 与命令行工具后执行：

```bash
flutter pub get
dart analyze
flutter test
flutter build macos --release
```

产物位置：`build/macos/Build/Products/Release/ET-ProComClient.app`

---

## CI/CD 自动构建

仓库内置 [`.github/workflows/build-cross-platform.yml`](.github/workflows/build-cross-platform.yml)，在推送至 `main`/`master`、提交 PR 或手动触发 `workflow_dispatch` 时自动执行：

1. **`analyze-and-test`**：运行 `dart analyze` 与 `flutter test -r expanded`（当前 42 项测试全部通过）。
2. **`build-windows`**：构建 Release 并打包 `ET-ProComClient-windows-x64.zip`。
3. **`build-linux`**：安装 GTK/AppIndicator 依赖后构建 Release 并打包 `ET-ProComClient-linux-x86_64.tar.gz`。
4. **`build-macos`**：构建 Release 并使用 `ditto -c -k --sequesterRsrc --keepParent` 打包 `ET-ProComClient-macos.zip`。

---

## 目录结构

```text
ET-ProComClient/
├── .github/workflows/
│   └── build-cross-platform.yml     # 三端自动分析、测试与打包流水线
├── assets/icons/                    # Windows .ico 与 Linux/macOS .png 托盘图标
├── docs/screenshots/                # README 展示截图
├── lib/
│   ├── main.dart                    # 应用入口与动态主题挂载
│   └── src/
│       ├── models/                  # 模式、设置、社区版、Pro 版与陶瓦数据模型
│       ├── services/                # 内核托管、进程调度、轮询、Pro API、Scaffolding、托盘
│       ├── state/                   # AppController 单网络状态机
│       ├── theme/                   # Material You 动态主题与跨平台字体栈
│       └── ui/                      # 主界面、高级设置、节点详情、日志与动效原语
├── linux/                           # Linux GTK Runner
├── macos/                           # macOS Cocoa Runner 与 Entitlements
├── windows/                         # Windows Win32 Runner 与 UAC 清单
└── test/                            # 单元与 Widget 测试（42 项）
```

---

## 安全与隐私设计

- **社区版零内置公共节点**：社区版不预设任何第三方公共服务器地址，所有对端 URI 均由用户显式填写。
- **敏感信息自动脱敏**：命令预览与运行日志均对 `--network-secret`、OAuth Token、Bootstrap Token 等凭据进行掩码处理。
- **陶瓦公共节点一致性**：陶瓦联机内置公共节点与 HMCL 启动器保持一致（动态拉取 `https://terracotta.glavo.site/nodes` 并合并官方回退节点），在高级设置中以只读锁定形式展示，避免误改导致无法与主流启动器互通。
- **安全压缩包解压**：下载的内核 ZIP 在解压前会逐条校验路径，拒绝目录穿越（`..`）与绝对路径条目。

---

## 致谢

- [EasyTier](https://github.com/EasyTier/EasyTier) —— 高性能去中心化异地组网内核
- [Terracotta](https://github.com/burningtnt/Terracotta) —— Minecraft 跨平台联机与 Scaffolding 协议实现
- [Flutter](https://flutter.dev/) —— 跨平台 UI 框架
