import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../models/app_settings.dart';
import '../models/community_config.dart';
import '../models/pro_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'advanced_settings_page.dart';
import 'logs_page.dart';
import 'peers_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.controller,
    this.onMinimizeToTray,
  });

  final AppController controller;
  final Future<void> Function()? onMinimizeToTray;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final TextEditingController _networkNameCtrl;
  late final TextEditingController _networkSecretCtrl;
  late final TextEditingController _peerUrisCtrl;
  late final TextEditingController _ipv4Ctrl;
  late final TextEditingController _hostnameCtrl;
  late final TextEditingController _manualServerCtrl;
  late final TextEditingController _manualTokenCtrl;

  final FocusNode _networkNameFocus = FocusNode();
  final FocusNode _networkSecretFocus = FocusNode();
  final FocusNode _peerUrisFocus = FocusNode();
  final FocusNode _ipv4Focus = FocusNode();
  final FocusNode _hostnameFocus = FocusNode();
  final FocusNode _manualServerFocus = FocusNode();
  final FocusNode _manualTokenFocus = FocusNode();

  bool _hideCommunitySecret = true;
  bool _hideProToken = true;

  @override
  void initState() {
    super.initState();
    final c = widget.controller.communityConfig;
    final p = widget.controller.proConfig;
    _networkNameCtrl = TextEditingController(text: c.networkName);
    _networkSecretCtrl = TextEditingController(text: c.networkSecret);
    _peerUrisCtrl = TextEditingController(text: c.peerUris.join('\n'));
    _ipv4Ctrl = TextEditingController(text: c.ipv4);
    _hostnameCtrl = TextEditingController(text: c.hostname);
    _manualServerCtrl = TextEditingController(text: p.manualConfigServer);
    _manualTokenCtrl = TextEditingController(text: p.manualBootstrapToken);
  }

  @override
  void dispose() {
    _networkNameCtrl.dispose();
    _networkSecretCtrl.dispose();
    _peerUrisCtrl.dispose();
    _ipv4Ctrl.dispose();
    _hostnameCtrl.dispose();
    _manualServerCtrl.dispose();
    _manualTokenCtrl.dispose();
    _networkNameFocus.dispose();
    _networkSecretFocus.dispose();
    _peerUrisFocus.dispose();
    _ipv4Focus.dispose();
    _hostnameFocus.dispose();
    _manualServerFocus.dispose();
    _manualTokenFocus.dispose();
    super.dispose();
  }

  void _syncTextControllers() {
    final c = widget.controller.communityConfig;
    final p = widget.controller.proConfig;
    _syncIfUnfocused(_networkNameCtrl, _networkNameFocus, c.networkName);
    _syncIfUnfocused(_networkSecretCtrl, _networkSecretFocus, c.networkSecret);
    _syncIfUnfocused(_peerUrisCtrl, _peerUrisFocus, c.peerUris.join('\n'));
    _syncIfUnfocused(_ipv4Ctrl, _ipv4Focus, c.ipv4);
    _syncIfUnfocused(_hostnameCtrl, _hostnameFocus, c.hostname);
    _syncIfUnfocused(
      _manualServerCtrl,
      _manualServerFocus,
      p.manualConfigServer,
    );
    _syncIfUnfocused(
      _manualTokenCtrl,
      _manualTokenFocus,
      p.manualBootstrapToken,
    );
  }

  void _syncIfUnfocused(
    TextEditingController ctrl,
    FocusNode focus,
    String target,
  ) {
    if (!focus.hasFocus && ctrl.text != target) {
      ctrl.text = target;
    }
  }

  void _openRoute(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        _syncTextControllers();

        final controller = widget.controller;
        final settings = controller.settings;
        final snapshot = controller.snapshot;
        final edition = settings.activeEdition;
        final accent = AppColors.accentFor(edition);
        final advCount = controller.communityConfig.advancedOptionCount;

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: <Widget>[
                _buildTopBar(context, controller, snapshot, advCount),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildEditionSwitcher(
                          context,
                          controller,
                          edition,
                          snapshot,
                        ),
                        const SizedBox(height: 12),
                        _buildHeroCard(
                          context,
                          controller,
                          snapshot,
                          edition,
                          accent,
                        ),
                        const SizedBox(height: 12),
                        if (edition == ClientEdition.community)
                          _buildCommunityQuickCard(
                            context,
                            controller,
                            advCount,
                          )
                        else
                          _buildProQuickCard(context, controller),
                      ],
                    ),
                  ),
                ),
                _buildBottomFooter(context, controller, settings),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppController controller,
    ConnectionSnapshot snapshot,
    int advCount,
  ) {
    final peerCount = snapshot.remotePeers.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[
                  AppColors.communityAccent,
                  AppColors.proAccent,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.hub_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 9),
          const Text(
            'ET-ProComClient',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (!controller.isElevated) ...<Widget>[
            const SizedBox(width: 8),
            Tooltip(
              message: '当前非管理员权限，点击提权重启以正常创建 WinTUN 网卡',
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => controller.relaunchAsAdmin(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Text(
                    '提权重启',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const Spacer(),
          IconButton(
            tooltip: '节点详情',
            onPressed: () => _openRoute(PeersPage(controller: controller)),
            icon: Badge(
              isLabelVisible: peerCount > 0,
              label: Text('$peerCount'),
              child: const Icon(Icons.devices_rounded, size: 20),
            ),
          ),
          IconButton(
            tooltip: '运行日志',
            onPressed: () => _openRoute(LogsPage(controller: controller)),
            icon: const Icon(Icons.article_outlined, size: 20),
          ),
          IconButton(
            tooltip: '高级设置',
            onPressed: () => _openRoute(
              AdvancedSettingsPage(
                controller: controller,
                initialTab:
                    controller.settings.activeEdition == ClientEdition.pro
                        ? 1
                        : 0,
              ),
            ),
            icon: Badge(
              isLabelVisible: advCount > 0,
              smallSize: 7,
              child: const Icon(Icons.tune_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditionSwitcher(
    BuildContext context,
    AppController controller,
    ClientEdition edition,
    ConnectionSnapshot snapshot,
  ) {
    final busy = snapshot.phase.isBusy;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _EditionSegmentButton(
              label: '社区版',
              selected: edition == ClientEdition.community,
              accent: AppColors.communityAccent,
              connectedDot:
                  edition == ClientEdition.community &&
                  snapshot.phase == ConnectionPhase.connected,
              enabled: !busy,
              onTap: () => controller.switchEdition(ClientEdition.community),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _EditionSegmentButton(
              label: 'Pro 版',
              selected: edition == ClientEdition.pro,
              accent: AppColors.proAccent,
              connectedDot:
                  edition == ClientEdition.pro &&
                  snapshot.phase == ConnectionPhase.connected,
              enabled: !busy,
              onTap: () => controller.switchEdition(ClientEdition.pro),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    AppController controller,
    ConnectionSnapshot snapshot,
    ClientEdition edition,
    Color accent,
  ) {
    final isConnected = snapshot.phase == ConnectionPhase.connected;
    final isActive = snapshot.phase.isActive;
    final isBusy = snapshot.phase.isBusy;
    final binariesMissing =
        controller.binaries?.isReady == false &&
        controller.settings.coreBinarySource == CoreBinarySource.managed;
    final progress = controller.downloadProgress;

    final buttonColor = isConnected
        ? accent
        : isActive
        ? accent.withValues(alpha: 0.85)
        : Theme.of(context).colorScheme.surfaceContainerHighest;

    final foregroundColor = isActive
        ? Colors.white
        : Theme.of(context).colorScheme.onSurface;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: isBusy ? null : () => controller.toggleConnection(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: buttonColor,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: isConnected
                          ? <BoxShadow>[
                              BoxShadow(
                                color: accent.withValues(alpha: 0.28),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: isBusy
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: foregroundColor,
                              ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.power_settings_new_rounded,
                                  size: 26,
                                  color: foregroundColor,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isActive ? '断开' : '连接',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: foregroundColor,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isConnected
                                  ? accent
                                  : snapshot.phase == ConnectionPhase.error
                                  ? AppColors.error
                                  : isBusy
                                  ? AppColors.warning
                                  : Theme.of(context).colorScheme.outline,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              snapshot.statusMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        snapshot.activeNetworkLabel.isNotEmpty
                            ? '${edition.label} · ${snapshot.activeNetworkLabel}'
                            : '${edition.label} · 单网络模式',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (snapshot.hostname.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          '节点名：${snapshot.hostname}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (binariesMissing || progress != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: progress != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  progress.stageMessage,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                              Text(
                                formatByteCount(progress.downloadedBytes),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(value: progress.fraction),
                        ],
                      )
                    : Row(
                        children: <Widget>[
                          const Icon(Icons.download_for_offline_outlined, size: 18),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              '未检测到 Win64 EasyTier 内核',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          FilledButton(
                            onPressed: isBusy
                                ? null
                                : () => controller.downloadCore(),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              '一键下载',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
            if (snapshot.errorDetail != null &&
                snapshot.errorDetail!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.32),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SelectableText(
                        snapshot.errorDetail!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isConnected) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: snapshot.virtualIpv4.isEmpty
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: snapshot.virtualIpv4),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '已复制虚拟 IP：${snapshot.virtualIpv4}',
                                      ),
                                    ),
                                  );
                                }
                              },
                        child: _HeroMetric(
                          label: '虚拟 IP',
                          value: snapshot.virtualIpv4.isEmpty
                              ? '分配中...'
                              : snapshot.virtualIpv4,
                          accent: accent,
                        ),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () =>
                            _openRoute(PeersPage(controller: controller)),
                        child: _HeroMetric(
                          label: '在线节点',
                          value:
                              '${snapshot.remotePeers.length}（P2P ${snapshot.p2pPeerCount}）',
                        ),
                      ),
                    ),
                    Expanded(
                      child: _HeroMetric(
                        label: '实时速率',
                        value:
                            '↓${formatSpeedBps(snapshot.rxRateBps)}\n↑${formatSpeedBps(snapshot.txRateBps)}',
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityQuickCard(
    BuildContext context,
    AppController controller,
    int advCount,
  ) {
    final c = controller.communityConfig;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Text(
                  '单网络基础参数',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                if (controller.snapshot.phase.isActive)
                  Text(
                    '修改参数后重连生效',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _networkNameCtrl,
              focusNode: _networkNameFocus,
              decoration: const InputDecoration(
                labelText: '网络名称 (--network-name)',
                hintText: '所有组网设备需一致',
              ),
              onChanged: (v) => controller.updateCommunityConfig(
                c.copyWith(networkName: v),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _networkSecretCtrl,
              focusNode: _networkSecretFocus,
              obscureText: _hideCommunitySecret,
              decoration: InputDecoration(
                labelText: '网络密码 (--network-secret)',
                hintText: '可选，建议设置较强密钥',
                suffixIcon: IconButton(
                  onPressed: () => setState(
                    () => _hideCommunitySecret = !_hideCommunitySecret,
                  ),
                  icon: Icon(
                    _hideCommunitySecret
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                ),
              ),
              onChanged: (v) => controller.updateCommunityConfig(
                c.copyWith(networkSecret: v),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _peerUrisCtrl,
              focusNode: _peerUrisFocus,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Peer URI（--peers，每行一个）',
                hintText: CommunityConfig.defaultPublicPeerUri,
              ),
              onChanged: (v) => controller.updateCommunityConfig(
                c.copyWith(
                  peerUris: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.add_link_rounded, size: 15),
                label: const Text(
                  '填入官方公共节点',
                  style: TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onPressed: () {
                  final items = List<String>.from(c.peerUris);
                  if (!items.contains(CommunityConfig.defaultPublicPeerUri)) {
                    items.add(CommunityConfig.defaultPublicPeerUri);
                  }
                  _peerUrisCtrl.text = items.join('\n');
                  controller.updateCommunityConfig(
                    c.copyWith(peerUris: items),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'DHCP 自动分配 IP',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    value: c.dhcp,
                    onChanged: (v) => controller.updateCommunityConfig(
                      c.copyWith(dhcp: v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                if (!c.dhcp) ...<Widget>[
                  Expanded(
                    child: TextField(
                      controller: _ipv4Ctrl,
                      focusNode: _ipv4Focus,
                      decoration: const InputDecoration(
                        labelText: '静态虚拟 IPv4',
                        hintText: '10.144.144.1',
                      ),
                      onChanged: (v) => controller.updateCommunityConfig(
                        c.copyWith(ipv4: v),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: TextField(
                    controller: _hostnameCtrl,
                    focusNode: _hostnameFocus,
                    decoration: const InputDecoration(
                      labelText: '本机主机名 (可选)',
                      hintText: '留空使用系统主机名',
                    ),
                    onChanged: (v) => controller.updateCommunityConfig(
                      c.copyWith(hostname: v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openRoute(
                AdvancedSettingsPage(controller: controller, initialTab: 0),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        advCount > 0
                            ? '社区版高级设置（已启用 $advCount 项）'
                            : '社区版高级设置（子网代理 / KCP / QUIC / FEC / ACL 等）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProQuickCard(BuildContext context, AppController controller) {
    final p = controller.proConfig;
    final session = controller.proSession;
    final prompt = controller.pendingAuthPrompt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Text(
                  'EasyTier Pro 单网络接入',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => controller.openProWebConsole(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Web 控制台 ↗', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (controller.proNoticeMessage != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  controller.proNoticeMessage!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
            if (p.authMethod == ProAuthMethod.deviceToken) ...<Widget>[
              TextField(
                controller: _manualServerCtrl,
                focusNode: _manualServerFocus,
                decoration: const InputDecoration(
                  labelText: 'Config Server URL',
                  hintText: ProConfig.defaultConfigServerUrl,
                ),
                onChanged: (v) => controller.updateProConfig(
                  p.copyWith(manualConfigServer: v),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _manualTokenCtrl,
                focusNode: _manualTokenFocus,
                obscureText: _hideProToken,
                decoration: InputDecoration(
                  labelText: '设备注册令牌 (Bootstrap Token)',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _hideProToken = !_hideProToken),
                    icon: Icon(
                      _hideProToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                  ),
                ),
                onChanged: (v) => controller.updateProConfig(
                  p.copyWith(manualBootstrapToken: v),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => controller.updateProConfig(
                    p.copyWith(authMethod: ProAuthMethod.consoleAccount),
                  ),
                  child: const Text('切换为控制台账号登录', style: TextStyle(fontSize: 12)),
                ),
              ),
            ] else if (session == null) ...<Widget>[
              if (controller.isAuthenticatingPro && prompt != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.proAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.proAccent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      const Text(
                        '请在浏览器中确认设备授权码',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        prompt.userCode,
                        style: const TextStyle(
                          fontFamily: 'Consolas',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                          color: AppColors.proAccent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: prompt.userCode),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('已复制授权码')),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text('复制授权码', style: TextStyle(fontSize: 12)),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: () => controller.openVerificationUrl(),
                            icon: const Icon(Icons.open_in_new_rounded, size: 15),
                            label: const Text('打开验证页', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => controller.cancelProDeviceAuth(),
                        child: const Text('取消登录', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ] else ...<Widget>[
                Text(
                  '登录 EasyTier Pro 控制台后，可选择工作区与单个网络快速接入，并与社区版随时互斥切换。',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: controller.isAuthenticatingPro
                      ? null
                      : () => unawaited(controller.startProDeviceAuth()),
                  icon: controller.isAuthenticatingPro
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.login_rounded, size: 18),
                  label: Text(
                    controller.isAuthenticatingPro
                        ? '正在获取授权码...'
                        : '控制台设备码登录',
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => controller.updateProConfig(
                      p.copyWith(authMethod: ProAuthMethod.deviceToken),
                    ),
                    child: const Text('改用设备令牌直连', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ] else ...<Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.proAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 16,
                      color: AppColors.proAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        session.user.displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '刷新网络列表',
                      onPressed: controller.isLoadingProNetworks
                          ? null
                          : () => controller.refreshProNetworks(),
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      tooltip: '退出账号',
                      onPressed: () => controller.logoutPro(),
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (session.user.workspaces.length > 1) ...<Widget>[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: session.user.workspaces.any(
                    (w) => w.id == p.selectedWorkspaceId,
                  )
                      ? p.selectedWorkspaceId
                      : session.user.workspaces.first.id,
                  decoration: const InputDecoration(labelText: 'Pro 工作区'),
                  items: session.user.workspaces
                      .map(
                        (w) => DropdownMenuItem<String>(
                          value: w.id,
                          child: Text(w.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v != null) {
                      controller.selectProWorkspace(v);
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
              if (controller.isLoadingProNetworks)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (controller.proNetworks.isEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          '当前工作区暂无可用网络，请在 Web 控制台创建。',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: () => controller.refreshProNetworks(),
                        child: const Text('刷新'),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: controller.proNetworks.any(
                    (n) => n.id == p.selectedNetworkId,
                  )
                      ? p.selectedNetworkId
                      : controller.proNetworks.first.id,
                  decoration: const InputDecoration(labelText: '选择接入网络（单网络）'),
                  items: controller.proNetworks
                      .map(
                        (n) => DropdownMenuItem<String>(
                          value: n.id,
                          child: Text(
                            n.ipv4Cidr.isEmpty
                                ? n.name
                                : '${n.name} (${n.ipv4Cidr})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v == null) return;
                    final net = controller.proNetworks.firstWhere(
                      (n) => n.id == v,
                    );
                    controller.selectProNetwork(net);
                  },
                ),
            ],
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openRoute(
                AdvancedSettingsPage(controller: controller, initialTab: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Pro 高级设置（Console 地址 / Machine ID / 令牌模式）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomFooter(
    BuildContext context,
    AppController controller,
    AppSettings settings,
  ) {
    final binaries = controller.binaries;
    final coreText = binaries?.isReady == true
        ? '${settings.coreBinarySource == CoreBinarySource.custom ? '自定义内核' : '内核'} ${controller.coreVersion ?? '就绪'}'
        : '未安装内核';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            binaries?.isReady == true
                ? Icons.check_circle_outline_rounded
                : Icons.info_outline_rounded,
            size: 14,
            color: binaries?.isReady == true
                ? AppColors.communityAccent
                : AppColors.warning,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              coreText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            settings.minimizeToTrayOnClose ? '托盘常驻：开' : '托盘常驻：关',
            style: TextStyle(
              fontSize: 11.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.onMinimizeToTray != null) ...<Widget>[
            const SizedBox(width: 6),
            IconButton(
              tooltip: '隐藏到系统托盘',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => widget.onMinimizeToTray?.call(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
            ),
          ],
        ],
      ),
    );
  }
}

class _EditionSegmentButton extends StatelessWidget {
  const _EditionSegmentButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.connectedDot,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final bool connectedDot;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Theme.of(context).cardColor : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: selected
                ? Border.all(color: accent.withValues(alpha: 0.45))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (connectedDot) ...<Widget>[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? accent
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    this.accent,
    this.maxLines = 1,
  });

  final String label;
  final String value;
  final Color? accent;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: accent,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}
