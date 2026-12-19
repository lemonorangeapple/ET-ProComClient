# ET-ProComClient

基于 Flutter 构建的跨平台桌面端（Windows / Linux / macOS）EasyTier 极简客户端，采用 Material You 动态色彩与流畅动效设计，支持 **EasyTier 社区版**、**EasyTier Pro 版** 与 **陶瓦联机（Terracotta / Scaffolding 协议）** 三模式一键互斥切换、单网络轻量配置、完整高级参数与系统托盘常驻。

## 核心特性

- **三模式随时切换（互斥单网络）**
  - **社区版模式**：支持填写网络名称（`--network-name`）、网络密码（`--network-secret`）、Peer URI（`--peers`）、DHCP / 静态虚拟 IPv4、本机主机名；不包含任何内置公共节点。
  - **Pro 版模式**：支持官方 EasyTier Pro 控制台（`https://api.console.easytier.net`）OAuth 设备码登录、工作区与单网络选择、自动注册凭据与切换网络自动卸载旧节点；同时提供设备注册令牌（Bootstrap Token）直连备选。
  - **陶瓦联机模式**：兼容 `burningtnt/Terracotta`（HMCL / PCL2 / ZalithLauncher2）标准 Scaffolding 协议，支持 `U/XXXX-XXXX-XXXX-XXXX` 房间码创建（房主）与加入（房客）、本机 Minecraft 局域网存档扫描与自动广播、TCP/UDP 自动端口转发与玩家列表心跳；内置公共节点与 HMCL 启动器统一（自动同步 `https://terracotta.glavo.site/nodes` 并合并官方内置回退节点，收进高级设置且锁定不可更改），默认启用 `--no-tun` 无需提权即可运行。
  - **无感切换**：顶部或系统托盘菜单随时切换社区版 / Pro 版 / 陶瓦联机，自动安全停止当前内核并按配置重连目标模式。
- **跨平台内核托管与权限管理**
  - 按当前操作系统与 CPU 架构自动匹配官方 EasyTier 发行包（`windows-x86_64` / `windows-arm64` / `linux-x86_64` / `linux-aarch64` / `macos-x86_64` / `macos-aarch64`），支持 Gitee → `ghfast.top` → GitHub 自动回退镜像与安全解压。
  - Linux / macOS 解压后自动为 `easytier-core` 与 `easytier-cli` 赋予可执行权限（`chmod +x`）；亦支持自定义本地可执行文件路径。
  - **权限策略**：Windows 默认配置 `requireAdministrator` 清单以支持 WinTUN；Linux 可通过 `pkexec` 提权或为 `easytier-core` 赋予 `setcap cap_net_admin,cap_net_raw+ep` 免 root 创建 TUN；macOS 支持 `osascript` 管理员提权以使用 `utun`。
- **极简小窗 & 高级设置分离**
  - 默认 `450×700` 紧凑桌面小窗，主界面只保留模式切换、连接大开关、核心状态摘要（虚拟 IP、在线节点数、实时速率）及当前模式核心参数。
  - 独立二级页面提供：社区版全量分组高级参数（网络路由、KCP/QUIC/FEC/P2P 调优、加密/Magic DNS/STUN、命令行脱敏预览）、Pro 高级设置、陶瓦联机高级设置（HMCL 统一锁定公共节点、P2P 仅直连、局域网广播、命令预览）、节点延迟与流量详情页、脱敏实时运行日志页。
- **系统托盘常驻**
  - Windows 使用 `.ico` 图标，Linux / macOS 使用 `.png` 图标；支持关闭最小化到托盘、启动隐藏到托盘、左键恢复窗口、右键菜单快速连接/断开/切换模式/退出（退出前自动清理子进程）。
  - macOS `AppDelegate` 已配置关闭窗口后保持后台常驻，且已关闭 App Sandbox 以允许调用外部内核与网络转发。

## 本地构建

### Windows（x64 / ARM64）

- 环境要求：Windows 10/11、Flutter `stable`（启用 `windows-desktop`）、Visual Studio 2022（「使用 C++ 的桌面开发」工作负载）。

```powershell
flutter pub get
dart analyze
flutter test
flutter build windows --release
```

编译产物位于 `build\windows\x64\runner\Release\`。

### Linux（x86_64 / ARM64）

- 环境要求：Ubuntu/Debian 等发行版、Flutter `stable`（启用 `linux-desktop`）、GTK 3 与 Ayatana AppIndicator 开发库。

```bash
sudo apt-get update
sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev libayatana-appindicator3-dev

flutter pub get
dart analyze
flutter test
flutter build linux --release
```

编译产物位于 `build/linux/x64/release/bundle/`。

如需免 `sudo` 运行社区版/Pro 版 TUN 模式，可对已下载或自定义的内核文件执行：

```bash
sudo setcap cap_net_admin,cap_net_raw+ep /path/to/easytier-core
```

### macOS（Apple Silicon / Intel）

- 环境要求：macOS、Xcode、Flutter `stable`（启用 `macos-desktop`）。

```bash
flutter pub get
dart analyze
flutter test
flutter build macos --release
```

编译产物位于 `build/macos/Build/Products/Release/ET-ProComClient.app`。

## GitHub Actions 自动构建

仓库内置 [`.github/workflows/build-cross-platform.yml`](.github/workflows/build-cross-platform.yml)，在推送至 `main`/`master`、提交 PR 或手动触发 `workflow_dispatch` 时，会自动执行：

1. `analyze-and-test`：`dart analyze` 与 `flutter test`
2. `build-windows`：`ET-ProComClient-windows-x64.zip`
3. `build-linux`：`ET-ProComClient-linux-x86_64.tar.gz`
4. `build-macos`：`ET-ProComClient-macos.zip`
