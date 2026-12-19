import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../models/app_settings.dart';
import '../models/community_config.dart';
import '../models/pro_models.dart';
import '../models/terracotta_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'advanced_settings_page.dart';
import 'logs_page.dart';
import 'motion.dart';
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
  late final TextEditingController _tcRoomCodeCtrl;
  late final TextEditingController _tcHostPortCtrl;
  late final TextEditingController _tcPlayerNameCtrl;

  final FocusNode _networkNameFocus = FocusNode();
  final FocusNode _networkSecretFocus = FocusNode();
  final FocusNode _peerUrisFocus = FocusNode();
  final FocusNode _ipv4Focus = FocusNode();
  final FocusNode _hostnameFocus = FocusNode();
  final FocusNode _manualServerFocus = FocusNode();
  final FocusNode _manualTokenFocus = FocusNode();
  final FocusNode _tcRoomCodeFocus = FocusNode();
  final FocusNode _tcHostPortFocus = FocusNode();
  final FocusNode _tcPlayerNameFocus = FocusNode();

  bool _hideCommunitySecret = true;
  bool _hideProToken = true;
  int _lastEditionIndex = 0;
  double _slideDirection = 1.0;

  @override
  void initState() {
    super.initState();
    _lastEditionIndex = widget.controller.settings.activeEdition.index;
    final c = widget.controller.communityConfig;
    final p = widget.controller.proConfig;
    final t = widget.controller.terracottaConfig;
    _networkNameCtrl = TextEditingController(text: c.networkName);
    _networkSecretCtrl = TextEditingController(text: c.networkSecret);
    _peerUrisCtrl = TextEditingController(text: c.peerUris.join('\n'));
    _ipv4Ctrl = TextEditingController(text: c.ipv4);
    _hostnameCtrl = TextEditingController(text: c.hostname);
    _manualServerCtrl = TextEditingController(text: p.manualConfigServer);
    _manualTokenCtrl = TextEditingController(text: p.manualBootstrapToken);
    _tcRoomCodeCtrl = TextEditingController(text: t.roomCode);
    _tcHostPortCtrl = TextEditingController(text: t.hostPort.toString());
    _tcPlayerNameCtrl = TextEditingController(text: t.playerName);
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
    _tcRoomCodeCtrl.dispose();
    _tcHostPortCtrl.dispose();
    _tcPlayerNameCtrl.dispose();
    _networkNameFocus.dispose();
    _networkSecretFocus.dispose();
    _peerUrisFocus.dispose();
    _ipv4Focus.dispose();
    _hostnameFocus.dispose();
    _manualServerFocus.dispose();
    _manualTokenFocus.dispose();
    _tcRoomCodeFocus.dispose();
    _tcHostPortFocus.dispose();
    _tcPlayerNameFocus.dispose();
    super.dispose();
  }

  void _syncTextControllers() {
    final c = widget.controller.communityConfig;
    final p = widget.controller.proConfig;
    final t = widget.controller.terracottaConfig;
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
    _syncIfUnfocused(_tcRoomCodeCtrl, _tcRoomCodeFocus, t.roomCode);
    _syncIfUnfocused(
      _tcHostPortCtrl,
      _tcHostPortFocus,
      t.hostPort.toString(),
    );
    _syncIfUnfocused(_tcPlayerNameCtrl, _tcPlayerNameFocus, t.playerName);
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
    Navigator.of(context).push(buildMaterialYouRoute<void>(page));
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
        if (edition.index != _lastEditionIndex) {
          _slideDirection = edition.index > _lastEditionIndex ? 1.0 : -1.0;
          _lastEditionIndex = edition.index;
        }
        final slideDir = _slideDirection;
        final accent = AppColors.accentFor(edition);
        final advCount = controller.communityConfig.advancedOptionCount;

        final quickCard = switch (edition) {
          ClientEdition.community => KeyedSubtree(
            key: const ValueKey<ClientEdition>(ClientEdition.community),
            child: _buildCommunityQuickCard(context, controller, advCount),
          ),
          ClientEdition.pro => KeyedSubtree(
            key: const ValueKey<ClientEdition>(ClientEdition.pro),
            child: _buildProQuickCard(context, controller),
          ),
          ClientEdition.terracotta => KeyedSubtree(
            key: const ValueKey<ClientEdition>(ClientEdition.terracotta),
            child: _buildTerracottaQuickCard(context, controller),
          ),
        };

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
                        AnimatedSize(
                          duration: AppMotion.medium,
                          curve: AppMotion.emphasizedDecelerate,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.none,
                          child: AnimatedSwitcher(
                            duration: AppMotion.medium,
                            switchInCurve: AppMotion.emphasizedDecelerate,
                            switchOutCurve: AppMotion.emphasizedAccelerate,
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: Alignment.topCenter,
                                children: <Widget>[
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              );
                            },
                            transitionBuilder: (child, animation) {
                              final isIncoming = child.key == quickCard.key;
                              final beginOffset = Offset(
                                isIncoming ? 0.05 * slideDir : -0.04 * slideDir,
                                0,
                              );
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: beginOffset,
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: quickCard,
                          ),
                        ),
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
    final scheme = Theme.of(context).colorScheme;
    final peerCount = snapshot.remotePeers.length;
    final tonalIconStyle = IconButton.styleFrom(
      backgroundColor: scheme.surfaceContainerHigh,
      foregroundColor: scheme.onSurfaceVariant,
      minimumSize: const Size(36, 36),
      fixedSize: const Size(36, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
      child: Row(
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.hub_rounded,
              color: scheme.onPrimaryContainer,
              size: 18,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    'ET-ProComClient',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (!controller.isElevated) ...<Widget>[
                  const SizedBox(width: 6),
                  Tooltip(
                    message:
                        '当前非管理员权限，点击提权重启以正常创建 ${controller.platformTarget.tunDriverLabel} 网卡',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => controller.relaunchAsAdmin(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '提权重启',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: '节点详情',
            style: tonalIconStyle,
            onPressed: () => _openRoute(PeersPage(controller: controller)),
            icon: Badge(
              isLabelVisible: peerCount > 0,
              label: Text('$peerCount'),
              child: const Icon(Icons.devices_rounded, size: 19),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: '运行日志',
            style: tonalIconStyle,
            onPressed: () => _openRoute(LogsPage(controller: controller)),
            icon: const Icon(Icons.article_outlined, size: 19),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: '高级设置',
            style: tonalIconStyle,
            onPressed: () => _openRoute(
              AdvancedSettingsPage(
                controller: controller,
                initialTab: switch (controller.settings.activeEdition) {
                  ClientEdition.community => 0,
                  ClientEdition.pro => 1,
                  ClientEdition.terracotta => 2,
                },
              ),
            ),
            icon: Badge(
              isLabelVisible: advCount > 0,
              smallSize: 7,
              child: const Icon(Icons.tune_rounded, size: 19),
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
    final isConnected = snapshot.phase == ConnectionPhase.connected;
    return SlidingPillBar(
      selectedIndex: edition.index,
      enabled: !busy,
      segments: <SlidingPillSegment>[
        SlidingPillSegment(
          label: '社区版',
          connectedDot: edition == ClientEdition.community && isConnected,
          onTap: () => controller.switchEdition(ClientEdition.community),
        ),
        SlidingPillSegment(
          label: 'Pro 版',
          connectedDot: edition == ClientEdition.pro && isConnected,
          onTap: () => controller.switchEdition(ClientEdition.pro),
        ),
        SlidingPillSegment(
          label: '陶瓦联机',
          connectedDot: edition == ClientEdition.terracotta && isConnected,
          onTap: () => controller.switchEdition(ClientEdition.terracotta),
        ),
      ],
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    AppController controller,
    ConnectionSnapshot snapshot,
    ClientEdition edition,
    Color accent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isConnected = snapshot.phase == ConnectionPhase.connected;
    final isActive = snapshot.phase.isActive;
    final isBusy = snapshot.phase.isBusy;
    final binariesMissing =
        controller.binaries?.isReady == false &&
        controller.settings.coreBinarySource == CoreBinarySource.managed;
    final progress = controller.downloadProgress;
    final hasError =
        snapshot.errorDetail != null && snapshot.errorDetail!.isNotEmpty;

    final heroSurfaceColor = isConnected
        ? Color.lerp(scheme.surfaceContainerLow, scheme.primaryContainer, 0.48)
        : scheme.surfaceContainerLow;

    final buttonColor = isConnected
        ? scheme.primary
        : isBusy
        ? scheme.secondaryContainer
        : scheme.primaryContainer;

    final foregroundColor = isConnected
        ? scheme.onPrimary
        : isBusy
        ? scheme.onSecondaryContainer
        : scheme.onPrimaryContainer;

    final buttonRadius = isConnected ? 34.0 : (isBusy ? 28.0 : 22.0);
    final metricTileColor = isLight
        ? scheme.surfaceContainerLowest
        : scheme.surface.withValues(alpha: 0.72);
    final powerKey = isBusy ? 'busy' : (isActive ? 'active' : 'idle');

    return AnimatedContainer(
      duration: AppMotion.medium,
      curve: AppMotion.emphasized,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: heroSurfaceColor,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              TactilePressScale(
                pressedScale: 0.92,
                enabled: !isBusy,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(buttonRadius),
                    onTap: isBusy ? null : () => controller.toggleConnection(),
                    child: AnimatedContainer(
                      duration: AppMotion.emphasizedDuration,
                      curve: AppMotion.emphasizedDecelerate,
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: buttonColor,
                        borderRadius: BorderRadius.circular(buttonRadius),
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.emphasizedDecelerate,
                          switchOutCurve: AppMotion.emphasizedAccelerate,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(
                                  begin: 0.78,
                                  end: 1.0,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: isBusy
                              ? SizedBox(
                                  key: ValueKey<String>(powerKey),
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: foregroundColor,
                                  ),
                                )
                              : Column(
                                  key: ValueKey<String>(powerKey),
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
                                        fontWeight: FontWeight.w700,
                                        color: foregroundColor,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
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
                        AnimatedContainer(
                          duration: AppMotion.medium,
                          curve: AppMotion.emphasized,
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isConnected
                                ? scheme.primary
                                : snapshot.phase == ConnectionPhase.error
                                ? scheme.error
                                : isBusy
                                ? AppColors.warning
                                : scheme.outline,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: AppMotion.fast,
                            switchInCurve: AppMotion.emphasizedDecelerate,
                            switchOutCurve: AppMotion.emphasizedAccelerate,
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: Alignment.centerLeft,
                                children: <Widget>[
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              );
                            },
                            transitionBuilder: (child, animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.25),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: Text(
                              snapshot.statusMessage,
                              key: ValueKey<String>(snapshot.statusMessage),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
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
                        color: scheme.onSurfaceVariant,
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
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SmoothExpand(
            show: binariesMissing || progress != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(18),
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
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                              Text(
                                formatByteCount(progress.downloadedBytes),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSecondaryContainer,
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
                          Icon(
                            Icons.download_for_offline_outlined,
                            size: 18,
                            color: scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '未检测到 ${controller.platformTarget.displayLabel} EasyTier 内核',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSecondaryContainer,
                              ),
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
            ),
          ),
          SmoothExpand(
            show: hasError,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SelectableText(
                        snapshot.errorDetail ?? '',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SmoothExpand(
            show: isConnected,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Material(
                      color: metricTileColor,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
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
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: _HeroMetric(
                            label: '虚拟 IP',
                            value: snapshot.virtualIpv4.isEmpty
                                ? '分配中...'
                                : snapshot.virtualIpv4,
                            accent: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Material(
                      color: metricTileColor,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () =>
                            _openRoute(PeersPage(controller: controller)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: _HeroMetric(
                            label: '在线节点',
                            value:
                                '${snapshot.remotePeers.length}（P2P ${snapshot.p2pPeerCount}）',
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: metricTileColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _HeroMetric(
                        label: '实时速率',
                        value:
                            '↓${formatSpeedBps(snapshot.rxRateBps)}\n↑${formatSpeedBps(snapshot.txRateBps)}',
                        maxLines: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityQuickCard(
    BuildContext context,
    AppController controller,
    int advCount,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final c = controller.communityConfig;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.hub_outlined,
                    size: 16,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  '单网络基础参数',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const Spacer(),
                if (controller.snapshot.phase.isActive)
                  Text(
                    '修改参数后重连生效',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
                hintText: '例如：tcp://peer.example.com:11010',
              ),
              onChanged: (v) => controller.updateCommunityConfig(
                c.copyWith(
                  peerUris: CommunityConfig.parseLineSeparatedItems(v),
                ),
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
            AnimatedSize(
              duration: AppMotion.fast,
              curve: AppMotion.emphasizedDecelerate,
              alignment: Alignment.topCenter,
              child: Row(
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
            ),
            const SizedBox(height: 12),
            TactilePressScale(
              pressedScale: 0.98,
              child: Material(
                color: scheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openRoute(
                    AdvancedSettingsPage(controller: controller, initialTab: 0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            advCount > 0
                                ? '社区版高级设置（已启用 $advCount 项）'
                                : '社区版高级设置（子网代理 / KCP / QUIC / FEC / ACL 等）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProQuickCard(BuildContext context, AppController controller) {
    final scheme = Theme.of(context).colorScheme;
    final p = controller.proConfig;
    final session = controller.proSession;
    final prompt = controller.pendingAuthPrompt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.cloud_done_outlined,
                    size: 16,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'EasyTier Pro 单网络接入',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => controller.openProWebConsole(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('Web 控制台', style: TextStyle(fontSize: 11.5)),
                      SizedBox(width: 3),
                      Icon(Icons.open_in_new_rounded, size: 13),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (controller.proNoticeMessage != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  controller.proNoticeMessage!,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
            AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.emphasizedDecelerate,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: AnimatedSwitcher(
                duration: AppMotion.fast,
                switchInCurve: AppMotion.emphasizedDecelerate,
                switchOutCurve: AppMotion.emphasizedAccelerate,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Column(
                  key: ValueKey<String>(
                    p.authMethod == ProAuthMethod.deviceToken
                        ? 'token'
                        : session != null
                        ? 'logged_in'
                        : (controller.isAuthenticatingPro && prompt != null)
                        ? 'prompt'
                        : 'logged_out',
                  ),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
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
                          child: const Text(
                            '切换为控制台账号登录',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ] else if (session == null) ...<Widget>[
                      if (controller.isAuthenticatingPro &&
                          prompt != null) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer.withValues(
                              alpha: 0.55,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                '请在浏览器中确认设备授权码',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SelectableText(
                                prompt.userCode,
                                style: TextStyle(
                                  fontFamily: AppTheme.monoFontFamily,
                                  fontFamilyFallback: AppTheme.monoFontFallback,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3,
                                  color: scheme.primary,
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
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('已复制授权码'),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      '复制授权码',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.icon(
                                    onPressed: () =>
                                        controller.openVerificationUrl(),
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      '打开验证页',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () =>
                                    controller.cancelProDeviceAuth(),
                                child: const Text(
                                  '取消登录',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...<Widget>[
                        Text(
                          '登录 EasyTier Pro 控制台后，可选择工作区与单个网络快速接入，并与社区版随时互斥切换。',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: controller.isAuthenticatingPro
                              ? null
                              : () =>
                                    unawaited(controller.startProDeviceAuth()),
                          icon: controller.isAuthenticatingPro
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.onPrimary,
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
                            child: const Text(
                              '改用设备令牌直连',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ] else ...<Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(
                            alpha: 0.55,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.verified_user_rounded,
                              size: 17,
                              color: scheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                session.user.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onPrimaryContainer,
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
                          decoration: const InputDecoration(
                            labelText: 'Pro 工作区',
                          ),
                          items: session.user.workspaces
                              .map(
                                (w) => DropdownMenuItem<String>(
                                  value: w.id,
                                  child: Text(
                                    w.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(20),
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
                                onPressed: () =>
                                    controller.refreshProNetworks(),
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
                          decoration: const InputDecoration(
                            labelText: '选择接入网络（单网络）',
                          ),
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
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TactilePressScale(
              pressedScale: 0.98,
              child: Material(
                color: scheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openRoute(
                    AdvancedSettingsPage(controller: controller, initialTab: 1),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Pro 高级设置（Console 地址 / Machine ID / 令牌模式）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTerracottaQuickCard(
    BuildContext context,
    AppController controller,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final t = controller.terracottaConfig;
    final state = controller.terracottaState;
    final isHost = t.role == TerracottaRole.host;
    final isConnected =
        controller.snapshot.phase == ConnectionPhase.connected &&
        controller.snapshot.activeEdition == ClientEdition.terracotta;
    final parsedRoom = TerracottaRoom.tryParse(t.roomCode);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.sports_esports_outlined,
                    size: 16,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '陶瓦联机（Minecraft）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  'Scaffolding 协议',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<TerracottaRole>(
              showSelectedIcon: false,
              segments: const <ButtonSegment<TerracottaRole>>[
                ButtonSegment<TerracottaRole>(
                  value: TerracottaRole.host,
                  label: Text(
                    '创建房间（房主）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                ButtonSegment<TerracottaRole>(
                  value: TerracottaRole.guest,
                  label: Text(
                    '加入房间（房客）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
              selected: <TerracottaRole>{t.role},
              onSelectionChanged: controller.snapshot.phase.isBusy
                  ? null
                  : (selection) {
                      controller.updateTerracottaConfig(
                        t.copyWith(role: selection.first),
                      );
                    },
            ),
            SmoothExpand(
              show: isConnected,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (state.activeRole == TerracottaRole.host) ...<Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '房间邀请码（发送给好友加入）',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (state.remoteMcPort != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'MC :${state.remoteMcPort}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: SelectableText(
                                state.activeRoomCode,
                                style: TextStyle(
                                  fontFamily: AppTheme.monoFontFamily,
                                  fontFamilyFallback: AppTheme.monoFontFallback,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: state.activeRoomCode),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已复制房间邀请码')),
                                  );
                                }
                              },
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 14),
                              label: const Text(
                                '复制邀请码',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ] else ...<Widget>[
                        Text(
                          '游戏直连地址（已尝试局域网自动广播）',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: SelectableText(
                                state.localJoinAddress.isEmpty
                                    ? '127.0.0.1'
                                    : state.localJoinAddress,
                                style: TextStyle(
                                  fontFamily: AppTheme.monoFontFamily,
                                  fontFamilyFallback: AppTheme.monoFontFallback,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                final addr = state.localJoinAddress.isEmpty
                                    ? '127.0.0.1'
                                    : state.localJoinAddress;
                                await Clipboard.setData(
                                  ClipboardData(text: addr),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已复制直连地址')),
                                  );
                                }
                              },
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 14),
                              label: const Text(
                                '复制直连地址',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (state.profiles.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: state.profiles
                              .map((profile) {
                                final roleBadge = switch (profile.kind) {
                                  'HOST' => '房主',
                                  'LOCAL' => '本机',
                                  _ => '房客',
                                };
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isLight
                                        ? scheme.surfaceContainerLowest
                                        : scheme.surface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$roleBadge · ${profile.name}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                );
                              })
                              .toList(growable: false),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tcRoomCodeCtrl,
              focusNode: _tcRoomCodeFocus,
              style: const TextStyle(
                fontFamily: AppTheme.monoFontFamily,
                fontFamilyFallback: AppTheme.monoFontFallback,
                fontSize: 12.5,
              ),
              decoration: InputDecoration(
                labelText: isHost ? '房间邀请码（可选，留空自动生成）' : '房间邀请码（必填）',
                hintText: 'U/XXXX-XXXX-XXXX-XXXX',
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isHost)
                      IconButton(
                        tooltip: '生成随机邀请码',
                        onPressed: () async {
                          final room =
                              await controller.generateTerracottaRoomCode();
                          _tcRoomCodeCtrl.text = room.code;
                        },
                        icon: const Icon(Icons.casino_outlined, size: 18),
                      ),
                    IconButton(
                      tooltip: '复制邀请码',
                      onPressed: t.roomCode.trim().isEmpty
                          ? null
                          : () async {
                              await Clipboard.setData(
                                ClipboardData(text: t.roomCode.trim()),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('已复制邀请码')),
                                );
                              }
                            },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                    ),
                  ],
                ),
              ),
              onChanged: (v) => controller.updateTerracottaConfig(
                t.copyWith(roomCode: v),
              ),
            ),
            if (!isHost && t.roomCode.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                parsedRoom != null
                    ? '校验通过：${parsedRoom.networkName}'
                    : '邀请码校验未通过（应为 U/XXXX-XXXX-XXXX-XXXX）',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: parsedRoom != null
                      ? AppColors.communityAccent
                      : scheme.error,
                ),
              ),
            ],
            SmoothExpand(
              show: isHost,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _tcHostPortCtrl,
                            focusNode: _tcHostPortFocus,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Minecraft 端口',
                              hintText: '默认 25565',
                            ),
                            onChanged: (v) {
                              final parsed = int.tryParse(v.trim());
                              if (parsed != null) {
                                controller.updateTerracottaConfig(
                                  t.copyWith(hostPort: parsed),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: state.isScanningLan
                              ? null
                              : () => controller.scanMinecraftLanWorlds(),
                          icon: state.isScanningLan
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.radar_rounded, size: 16),
                          label: Text(
                            state.isScanningLan ? '扫描中' : '扫描局域网',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    SmoothExpand(
                      show: state.discoveredLanWorlds.isNotEmpty,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: state.discoveredLanWorlds
                              .map(
                                (world) => ActionChip(
                                  label: Text(
                                    ':${world.port} ${world.motd}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  onPressed: () {
                                    _tcHostPortCtrl.text = world.port
                                        .toString();
                                    controller.updateTerracottaConfig(
                                      t.copyWith(hostPort: world.port),
                                    );
                                  },
                                ),
                              )
                              .toList(growable: false),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tcPlayerNameCtrl,
              focusNode: _tcPlayerNameFocus,
              decoration: const InputDecoration(
                labelText: '玩家昵称（可选）',
                hintText: '用于房间成员列表展示',
              ),
              onChanged: (v) => controller.updateTerracottaConfig(
                t.copyWith(playerName: v),
              ),
            ),
            const SizedBox(height: 12),
            TactilePressScale(
              pressedScale: 0.98,
              child: Material(
                color: scheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openRoute(
                    AdvancedSettingsPage(controller: controller, initialTab: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '陶瓦联机高级设置（内置节点 / P2P / 广播 / 命令预览）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                  ),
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
    final scheme = Theme.of(context).colorScheme;
    final binaries = controller.binaries;
    final coreText = binaries?.isReady == true
        ? '${settings.coreBinarySource == CoreBinarySource.custom ? '自定义内核' : '内核'} ${controller.coreVersion ?? '就绪'}'
        : '未安装内核';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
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
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              settings.minimizeToTrayOnClose ? '托盘常驻：开' : '托盘常驻：关',
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurfaceVariant,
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
