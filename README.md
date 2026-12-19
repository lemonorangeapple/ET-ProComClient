# ET-ProComClient

基于 Flutter 构建的 Windows 64 位（Win64）EasyTier 极简桌面客户端，支持 **EasyTier 社区版**、**EasyTier Pro 版** 与 **陶瓦联机（Terracotta / Scaffolding 协议）** 三模式一键互斥切换、单网络轻量配置、完整高级参数与系统托盘常驻。

## 核心特性

- **三模式随时切换（互斥单网络）**
  - **社区版模式**：支持填写网络名称（`--network-name`）、网络密码（`--network-secret`）、Peer URI（`--peers`）、DHCP / 静态虚拟 IPv4、本机主机名。
  - **Pro 版模式**：支持官方 EasyTier Pro 控制台（`https://api.console.easytier.net`）OAuth 设备码登录、工作区与单网络选择、自动注册凭据与切换网络自动卸载旧节点；同时提供设备注册令牌（Bootstrap Token）直连备选。
  - **陶瓦联机模式**：兼容 `burningtnt/Terracotta`（HMCL / PCL2 / ZalithLauncher2）标准 Scaffolding 协议，支持 `U/XXXX-XXXX-XXXX-XXXX` 房间码创建（房主）与加入（房客）、本机 Minecraft 局域网存档扫描与自动广播、TCP/UDP 自动端口转发与玩家列表心跳；内置公共节点与 HMCL 启动器统一（自动同步 `https://terracotta.glavo.site/nodes` 并合并官方内置回退节点，收进高级设置且锁定不可更改，社区版仍保持无内置公共节点），默认启用 `--no-tun` 无需管理员提权即可运行。
  - **无感切换**：顶部或系统托盘菜单随时切换社区版 / Pro 版 / 陶瓦联机，自动安全停止当前内核并按配置重连目标模式。
- **Win64 内核托管与提权运行**
  - 内置一键下载 Win64 EasyTier 内核（支持 Gitee → `ghfast.top` → GitHub 自动回退镜像），自动校验解压 `easytier-core.exe`、`easytier-cli.exe` 与 `wintun.dll`；亦支持自定义本地可执行文件路径。
  - Windows 清单默认配置 `requireAdministrator`（保证 WinTUN 虚拟网卡创建权限），并配备运行时权限检测与一键提权重启入口。
- **极简小窗 & 高级设置分离**
  - 默认 `450×700` 紧凑桌面小窗，主界面只保留模式切换、连接大开关、核心状态摘要（虚拟 IP、在线节点数、实时速率）及当前模式核心参数。
  - 独立二级页面提供：社区版全量分组高级参数（网络路由、KCP/QUIC/FEC/P2P 调优、加密/Magic DNS/STUN、命令行脱敏预览）、Pro 高级设置、陶瓦联机高级设置（P2P 仅直连、局域网广播、命令预览）、节点延迟与流量详情页、脱敏实时运行日志页。
- **系统托盘常驻**
  - 支持关闭最小化到托盘、启动隐藏到托盘、左键恢复窗口、右键菜单快速连接/断开/切换模式/退出（退出前自动清理子进程）。

## 本地构建（Windows x64）

### 环境要求

- Windows 10 / 11 (x64)
- Flutter `stable`（已启用 `windows-desktop`）
- Visual Studio 2022（含「使用 C++ 的桌面开发」工作负载）

### 构建命令

```powershell
flutter pub get
dart analyze
flutter test
flutter build windows --release
```

编译产物位于 `build\windows\x64\runner\Release\`。

## GitHub Actions 自动构建

仓库内置 [`.github/workflows/build-windows.yml`](.github/workflows/build-windows.yml)，在推送至 `main`/`master`、提交 PR 或手动触发 `workflow_dispatch` 时，会在 `windows-latest` 上自动执行静态分析、单元测试与 `flutter build windows --release`，并生成 `ET-ProComClient-windows-x64.zip` 产物供下载使用。
