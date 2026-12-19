import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/community_config.dart';
import '../models/pro_models.dart';
import '../models/terracotta_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

class AdvancedSettingsPage extends StatefulWidget {
  const AdvancedSettingsPage({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  final AppController controller;
  final int initialTab;

  @override
  State<AdvancedSettingsPage> createState() => _AdvancedSettingsPageState();
}

class _AdvancedSettingsPageState extends State<AdvancedSettingsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Community advanced text controllers
  late final TextEditingController _instanceNameCtrl;
  late final TextEditingController _devNameCtrl;
  late final TextEditingController _mtuCtrl;
  late final TextEditingController _rpcPortCtrl;
  late final TextEditingController _listenersCtrl;
  late final TextEditingController _externalNodeCtrl;
  late final TextEditingController _proxyNetworksCtrl;
  late final TextEditingController _manualRoutesCtrl;
  late final TextEditingController _exitNodesCtrl;
  late final TextEditingController _socks5PortCtrl;
  late final TextEditingController _portForwardsCtrl;
  late final TextEditingController _quicPortCtrl;
  late final TextEditingController _multiThreadCountCtrl;
  late final TextEditingController _tldDnsZoneCtrl;
  late final TextEditingController _stunServersCtrl;
  late final TextEditingController _extraArgsCtrl;

  // Pro text controllers
  late final TextEditingController _consoleUrlCtrl;
  late final TextEditingController _manualServerCtrl;
  late final TextEditingController _manualTokenCtrl;
  late final TextEditingController _proRpcPortCtrl;
  late final TextEditingController _proExtraArgsCtrl;

  // Terracotta text controllers
  late final TextEditingController _tcRpcPortCtrl;
  late final TextEditingController _tcExtraArgsCtrl;

  // Core & System text controllers
  late final TextEditingController _preferredVersionCtrl;
  late final TextEditingController _customCorePathCtrl;
  late final TextEditingController _customCliPathCtrl;

  bool _hideManualToken = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    final c = widget.controller.communityConfig;
    final p = widget.controller.proConfig;
    final t = widget.controller.terracottaConfig;
    final s = widget.controller.settings;

    _instanceNameCtrl = TextEditingController(text: c.instanceName);
    _devNameCtrl = TextEditingController(text: c.devName);
    _mtuCtrl = TextEditingController(text: c.mtu?.toString() ?? '');
    _rpcPortCtrl = TextEditingController(text: c.rpcPortalPort.toString());
    _listenersCtrl = TextEditingController(text: c.listeners.join('\n'));
    _externalNodeCtrl = TextEditingController(text: c.externalNode);
    _proxyNetworksCtrl = TextEditingController(
      text: c.proxyNetworks.join('\n'),
    );
    _manualRoutesCtrl = TextEditingController(text: c.manualRoutes.join('\n'));
    _exitNodesCtrl = TextEditingController(text: c.exitNodes.join('\n'));
    _socks5PortCtrl = TextEditingController(
      text: c.socks5Port?.toString() ?? '',
    );
    _portForwardsCtrl = TextEditingController(text: c.portForwards.join('\n'));
    _quicPortCtrl = TextEditingController(
      text: c.quicListenPort?.toString() ?? '',
    );
    _multiThreadCountCtrl = TextEditingController(
      text: c.multiThreadCount?.toString() ?? '',
    );
    _tldDnsZoneCtrl = TextEditingController(text: c.tldDnsZone);
    _stunServersCtrl = TextEditingController(text: c.stunServers.join('\n'));
    _extraArgsCtrl = TextEditingController(text: c.extraArgs);

    _consoleUrlCtrl = TextEditingController(text: p.consoleBaseUrl);
    _manualServerCtrl = TextEditingController(text: p.manualConfigServer);
    _manualTokenCtrl = TextEditingController(text: p.manualBootstrapToken);
    _proRpcPortCtrl = TextEditingController(text: p.rpcPortalPort.toString());
    _proExtraArgsCtrl = TextEditingController(text: p.extraArgs);

    _tcRpcPortCtrl = TextEditingController(text: t.rpcPortalPort.toString());
    _tcExtraArgsCtrl = TextEditingController(text: t.extraArgs);

    _preferredVersionCtrl = TextEditingController(text: s.preferredCoreVersion);
    _customCorePathCtrl = TextEditingController(text: s.customCorePath);
    _customCliPathCtrl = TextEditingController(text: s.customCliPath);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _instanceNameCtrl.dispose();
    _devNameCtrl.dispose();
    _mtuCtrl.dispose();
    _rpcPortCtrl.dispose();
    _listenersCtrl.dispose();
    _externalNodeCtrl.dispose();
    _proxyNetworksCtrl.dispose();
    _manualRoutesCtrl.dispose();
    _exitNodesCtrl.dispose();
    _socks5PortCtrl.dispose();
    _portForwardsCtrl.dispose();
    _quicPortCtrl.dispose();
    _multiThreadCountCtrl.dispose();
    _tldDnsZoneCtrl.dispose();
    _stunServersCtrl.dispose();
    _extraArgsCtrl.dispose();
    _consoleUrlCtrl.dispose();
    _manualServerCtrl.dispose();
    _manualTokenCtrl.dispose();
    _proRpcPortCtrl.dispose();
    _proExtraArgsCtrl.dispose();
    _tcRpcPortCtrl.dispose();
    _tcExtraArgsCtrl.dispose();
    _preferredVersionCtrl.dispose();
    _customCorePathCtrl.dispose();
    _customCliPathCtrl.dispose();
    super.dispose();
  }

  void _syncCommunityControllers(CommunityConfig c) {
    _instanceNameCtrl.text = c.instanceName;
    _devNameCtrl.text = c.devName;
    _mtuCtrl.text = c.mtu?.toString() ?? '';
    _rpcPortCtrl.text = c.rpcPortalPort.toString();
    _listenersCtrl.text = c.listeners.join('\n');
    _externalNodeCtrl.text = c.externalNode;
    _proxyNetworksCtrl.text = c.proxyNetworks.join('\n');
    _manualRoutesCtrl.text = c.manualRoutes.join('\n');
    _exitNodesCtrl.text = c.exitNodes.join('\n');
    _socks5PortCtrl.text = c.socks5Port?.toString() ?? '';
    _portForwardsCtrl.text = c.portForwards.join('\n');
    _quicPortCtrl.text = c.quicListenPort?.toString() ?? '';
    _multiThreadCountCtrl.text = c.multiThreadCount?.toString() ?? '';
    _tldDnsZoneCtrl.text = c.tldDnsZone;
    _stunServersCtrl.text = c.stunServers.join('\n');
    _extraArgsCtrl.text = c.extraArgs;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '高级设置',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(50),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    labelColor: scheme.onPrimaryContainer,
                    unselectedLabelColor: scheme.onSurfaceVariant,
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    splashBorderRadius: BorderRadius.circular(999),
                    tabs: const <Tab>[
                      Tab(text: '社区版'),
                      Tab(text: 'Pro 版'),
                      Tab(text: '陶瓦联机'),
                      Tab(text: '内核与系统'),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: <Widget>[
              _buildCommunityTab(context),
              _buildProTab(context),
              _buildTerracottaTab(context),
              _buildSystemTab(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommunityTab(BuildContext context) {
    final c = widget.controller.communityConfig;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: _staggerCards(<Widget>[
        _GroupCard(
          title: '网络与路由',
          initiallyExpanded: true,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _instanceNameCtrl,
                    decoration: const InputDecoration(
                      labelText: '实例名 (--instance-name)',
                    ),
                    onChanged: (v) => widget.controller.updateCommunityConfig(
                      c.copyWith(instanceName: v),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _rpcPortCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'RPC 端口'),
                    onChanged: (v) {
                      final parsed = int.tryParse(v.trim());
                      if (parsed != null) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(rpcPortalPort: parsed),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _devNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'TUN 网卡名 (可选)',
                      hintText: '留空自动分配',
                    ),
                    onChanged: (v) => widget.controller.updateCommunityConfig(
                      c.copyWith(devName: v),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _mtuCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'MTU',
                      hintText: '默认 1360',
                    ),
                    onChanged: (v) {
                      final t = v.trim();
                      if (t.isEmpty) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(clearMtu: true),
                        );
                      } else {
                        final parsed = int.tryParse(t);
                        if (parsed != null) {
                          widget.controller.updateCommunityConfig(
                            c.copyWith(mtu: parsed),
                          );
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('禁用监听 (--no-listener)', style: TextStyle(fontSize: 13)),
              subtitle: const Text('仅主动连接 Peer，不监听入站端口', style: TextStyle(fontSize: 11.5)),
              value: c.noListener,
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(noListener: v),
              ),
            ),
            SmoothExpand(
              show: !c.noListener,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _listenersCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '监听地址 (--listeners，每行一个)',
                    hintText: '如 11010 或 tcp://0.0.0.0:11010',
                  ),
                  onChanged: (v) => widget.controller.updateCommunityConfig(
                    c.copyWith(
                      listeners: CommunityConfig.parseLineSeparatedItems(v),
                    ),
                  ),
                ),
              ),
            ),
            TextField(
              controller: _externalNodeCtrl,
              decoration: const InputDecoration(
                labelText: '外部共享发现节点 (-e / --external-node)',
                hintText: '如 tcp://node.example.com:11010',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(externalNode: v),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _proxyNetworksCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '子网代理网段 (--proxy-networks，每行一个)',
                hintText: '如 192.168.1.0/24 或 10.0.0.0/24->192.168.0.0/24',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(
                  proxyNetworks: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _manualRoutesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '手动路由 CIDR (--manual-routes，每行一个)',
                hintText: '填写后将覆盖远端下发的子网路由',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(
                  manualRoutes: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _socks5PortCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'SOCKS5 代理端口',
                      hintText: '如 1080',
                    ),
                    onChanged: (v) {
                      final t = v.trim();
                      if (t.isEmpty) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(clearSocks5Port: true),
                        );
                      } else {
                        final parsed = int.tryParse(t);
                        if (parsed != null) {
                          widget.controller.updateCommunityConfig(
                            c.copyWith(socks5Port: parsed),
                          );
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('作为出口节点', style: TextStyle(fontSize: 12.5)),
                    value: c.enableExitNode,
                    onChanged: (v) => widget.controller.updateCommunityConfig(
                      c.copyWith(enableExitNode: v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _exitNodesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '全局出口节点虚拟 IP (--exit-nodes，每行一个)',
                hintText: '如 10.144.144.1',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(
                  exitNodes: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _portForwardsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '端口转发 (--port-forward，每行一个)',
                hintText: '如 tcp://0.0.0.0:8080/10.144.144.2:80',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(
                  portForwards: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _GroupCard(
          title: '传输优化与 P2P 打洞',
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: CommunityConfig.supportedProtocols.contains(
                      c.defaultProtocol,
                    )
                        ? c.defaultProtocol
                        : '',
                    decoration: const InputDecoration(labelText: '默认传输协议'),
                    items: CommunityConfig.supportedProtocols
                        .map(
                          (p) => DropdownMenuItem<String>(
                            value: p,
                            child: Text(p.isEmpty ? '自动默认' : p.toUpperCase()),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(defaultProtocol: v),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: CommunityConfig.supportedCompressions.contains(
                      c.compression,
                    )
                        ? c.compression
                        : 'none',
                    decoration: const InputDecoration(labelText: '数据压缩算法'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: 'none', child: Text('不压缩 (none)')),
                      DropdownMenuItem(value: 'zstd', child: Text('Zstd 压缩')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(compression: v),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _compactSwitch(
              '延迟优先路由 (--latency-first)',
              c.latencyFirst,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(latencyFirst: v),
              ),
            ),
            _compactSwitch(
              '启用 KCP 代理 (--enable-kcp-proxy)',
              c.enableKcpProxy,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(enableKcpProxy: v),
              ),
            ),
            _compactSwitch(
              '禁止他端向本机发起 KCP (--disable-kcp-input)',
              c.disableKcpInput,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableKcpInput: v),
              ),
            ),
            _compactSwitch(
              '启用 QUIC 代理 (--enable-quic-proxy)',
              c.enableQuicProxy,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(enableQuicProxy: v),
              ),
            ),
            _compactSwitch(
              '禁止他端向本机发起 QUIC (--disable-quic-input)',
              c.disableQuicInput,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableQuicInput: v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: TextField(
                controller: _quicPortCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'QUIC 监听端口 (0 为随机)',
                ),
                onChanged: (v) {
                  final t = v.trim();
                  if (t.isEmpty) {
                    widget.controller.updateCommunityConfig(
                      c.copyWith(clearQuicListenPort: true),
                    );
                  } else {
                    final parsed = int.tryParse(t);
                    if (parsed != null) {
                      widget.controller.updateCommunityConfig(
                        c.copyWith(quicListenPort: parsed),
                      );
                    }
                  }
                },
              ),
            ),
            _compactSwitch(
              '启用 UDP FEC 前向纠错 (--enable-udp-fec)',
              c.enableUdpFec,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(enableUdpFec: v),
              ),
            ),
            _compactSwitch(
              '多线程运行时 (--multi-thread)',
              c.multiThread,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(multiThread: v),
              ),
            ),
            SmoothExpand(
              show: c.multiThread,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: TextField(
                  controller: _multiThreadCountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '线程数 (--multi-thread-count，≥2)',
                  ),
                  onChanged: (v) {
                    final t = v.trim();
                    if (t.isEmpty) {
                      widget.controller.updateCommunityConfig(
                        c.copyWith(clearMultiThreadCount: true),
                      );
                    } else {
                      final parsed = int.tryParse(t);
                      if (parsed != null) {
                        widget.controller.updateCommunityConfig(
                          c.copyWith(multiThreadCount: parsed),
                        );
                      }
                    }
                  },
                ),
              ),
            ),
            const Divider(height: 16),
            _compactSwitch(
              '禁用普通自动 P2P (--disable-p2p)',
              c.disableP2p,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableP2p: v),
              ),
            ),
            _compactSwitch(
              '仅使用 P2P 通信 (--p2p-only)',
              c.p2pOnly,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(p2pOnly: v),
              ),
            ),
            _compactSwitch(
              '按需懒加载 P2P (--lazy-p2p)',
              c.lazyP2p,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(lazyP2p: v),
              ),
            ),
            _compactSwitch(
              '要求对端主动向本机建连 (--need-p2p)',
              c.needP2p,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(needP2p: v),
              ),
            ),
            _compactSwitch(
              '禁用 UDP 打洞 (--disable-udp-hole-punching)',
              c.disableUdpHolePunching,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableUdpHolePunching: v),
              ),
            ),
            _compactSwitch(
              '禁用 TCP 打洞 (--disable-tcp-hole-punching)',
              c.disableTcpHolePunching,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableTcpHolePunching: v),
              ),
            ),
            _compactSwitch(
              '禁用对称型 NAT4 打洞 (--disable-sym-hole-punching)',
              c.disableSymHolePunching,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableSymHolePunching: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _GroupCard(
          title: '安全、DNS 与系统',
          children: <Widget>[
            _compactSwitch(
              '禁用通信加密 (-u / --disable-encryption)',
              c.disableEncryption,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableEncryption: v),
              ),
            ),
            SmoothExpand(
              show: !c.disableEncryption,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue:
                      CommunityConfig.supportedEncryptionAlgorithms.contains(
                        c.encryptionAlgorithm,
                      )
                      ? c.encryptionAlgorithm
                      : '',
                  decoration: const InputDecoration(labelText: '加密算法'),
                  items: CommunityConfig.supportedEncryptionAlgorithms
                      .map(
                        (a) => DropdownMenuItem<String>(
                          value: a,
                          child: Text(a.isEmpty ? '默认算法' : a),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v != null) {
                      widget.controller.updateCommunityConfig(
                        c.copyWith(encryptionAlgorithm: v),
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 4),
            _compactSwitch(
              '私有模式（拒绝其他网络经本机中转）',
              c.privateMode,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(privateMode: v),
              ),
            ),
            _compactSwitch(
              '禁用 IPv6 (--disable-ipv6)',
              c.disableIpv6,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(disableIpv6: v),
              ),
            ),
            _compactSwitch(
              '无 TUN 模式 (--no-tun，无需创建虚拟网卡)',
              c.noTun,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(noTun: v),
              ),
            ),
            _compactSwitch(
              '使用 smoltcp 用户态协议栈 (--use-smoltcp)',
              c.useSmoltcp,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(useSmoltcp: v),
              ),
            ),
            _compactSwitch(
              '系统内核转发子网代理 (--proxy-forward-by-system)',
              c.proxyForwardBySystem,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(proxyForwardBySystem: v),
              ),
            ),
            _compactSwitch(
              '启用 Magic DNS (--accept-dns)',
              c.acceptDns,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(acceptDns: v),
              ),
            ),
            SmoothExpand(
              show: c.acceptDns,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: _tldDnsZoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Magic DNS 顶级域 (--tld-dns-zone)',
                    hintText: '默认 et.net.',
                  ),
                  onChanged: (v) => widget.controller.updateCommunityConfig(
                    c.copyWith(tldDnsZone: v),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            _compactSwitch(
              '绑定物理网卡 (--bind-device，避免路由环路)',
              c.bindDevice,
              (v) => widget.controller.updateCommunityConfig(
                c.copyWith(bindDevice: v),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _stunServersCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '自定义 STUN 服务器 (--stun-servers，每行一个)',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(
                  stunServers: CommunityConfig.parseLineSeparatedItems(v),
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
                    isExpanded: true,
              initialValue: CommunityConfig.supportedLogLevels.contains(
                c.consoleLogLevel,
              )
                  ? c.consoleLogLevel
                  : 'info',
              decoration: const InputDecoration(labelText: '内核控制台日志级别'),
              items: CommunityConfig.supportedLogLevels
                  .map(
                    (lvl) =>
                        DropdownMenuItem<String>(value: lvl, child: Text(lvl)),
                  )
                  .toList(growable: false),
              onChanged: (v) {
                if (v != null) {
                  widget.controller.updateCommunityConfig(
                    c.copyWith(consoleLogLevel: v),
                  );
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        _GroupCard(
          title: '附加 CLI 参数与命令行预览',
          children: <Widget>[
            TextField(
              controller: _extraArgsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '附加原始参数',
                hintText: '例如 --relay-network-whitelist my-net',
              ),
              onChanged: (v) => widget.controller.updateCommunityConfig(
                c.copyWith(extraArgs: v),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SelectableText(
                c.toRedactedCommandPreview(
                  executable: widget.controller.coreExecutableName,
                ),
                style: const TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontFamilyFallback: AppTheme.monoFontFallback,
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: c.toRedactedCommandPreview(
                          executable: widget.controller.coreExecutableName,
                        ),
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已复制脱敏命令')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('复制命令'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    await widget.controller.resetCommunityAdvancedDefaults();
                    _syncCommunityControllers(
                      widget.controller.communityConfig,
                    );
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: const Text('恢复默认值'),
                ),
              ],
            ),
          ],
        ),
      ]),
    );
  }

  Widget _buildProTab(BuildContext context) {
    final p = widget.controller.proConfig;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: _staggerCards(<Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  '接入与认证方式',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                SegmentedButton<ProAuthMethod>(
                  segments: const <ButtonSegment<ProAuthMethod>>[
                    ButtonSegment(
                      value: ProAuthMethod.consoleAccount,
                      label: Text('控制台账号登录'),
                      icon: Icon(Icons.account_circle_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: ProAuthMethod.deviceToken,
                      label: Text('设备令牌直连'),
                      icon: Icon(Icons.vpn_key_outlined, size: 16),
                    ),
                  ],
                  selected: <ProAuthMethod>{p.authMethod},
                  onSelectionChanged: (selection) {
                    widget.controller.updateProConfig(
                      p.copyWith(authMethod: selection.first),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _consoleUrlCtrl,
                  decoration: InputDecoration(
                    labelText: 'Console API 地址',
                    suffixIcon: IconButton(
                      tooltip: '恢复官方默认地址',
                      onPressed: () {
                        _consoleUrlCtrl.text = ProConfig.defaultConsoleBaseUrl;
                        widget.controller.updateProConfig(
                          p.copyWith(
                            consoleBaseUrl: ProConfig.defaultConsoleBaseUrl,
                          ),
                        );
                      },
                      icon: const Icon(Icons.restore_rounded, size: 18),
                    ),
                  ),
                  onChanged: (v) => widget.controller.updateProConfig(
                    p.copyWith(consoleBaseUrl: v),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '单网络模式：切换网络时自动退出旧网络',
                    style: TextStyle(fontSize: 13),
                  ),
                  subtitle: const Text(
                    '确保本机在 Pro 控制台中同一时刻仅挂载 1 个网络',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: p.detachPreviousNetworkOnSwitch,
                  onChanged: (v) => widget.controller.updateProConfig(
                    p.copyWith(detachPreviousNetworkOnSwitch: v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  '设备令牌直连参数（备选方式）',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _manualServerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Config Server URL',
                    hintText: ProConfig.defaultConfigServerUrl,
                  ),
                  onChanged: (v) => widget.controller.updateProConfig(
                    p.copyWith(manualConfigServer: v),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _manualTokenCtrl,
                  obscureText: _hideManualToken,
                  decoration: InputDecoration(
                    labelText: '设备注册令牌 (Bootstrap Token)',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _hideManualToken = !_hideManualToken),
                      icon: Icon(
                        _hideManualToken
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                  onChanged: (v) => widget.controller.updateProConfig(
                    p.copyWith(manualBootstrapToken: v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  '设备标识与运行时',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  '本机 Machine ID（用于 Pro 控制台唯一设备识别）',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: SelectableText(
                          widget.controller.machineId,
                          style: const TextStyle(
                            fontFamily: AppTheme.monoFontFamily,
                            fontFamilyFallback: AppTheme.monoFontFallback,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '复制 Machine ID',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: widget.controller.machineId),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('已复制 Machine ID'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                      ),
                      IconButton(
                        tooltip: '重置 Machine ID',
                        onPressed: () => widget.controller.resetMachineId(),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 130,
                      child: TextField(
                        controller: _proRpcPortCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Pro RPC 端口',
                        ),
                        onChanged: (v) {
                          final parsed = int.tryParse(v.trim());
                          if (parsed != null) {
                            widget.controller.updateProConfig(
                              p.copyWith(rpcPortalPort: parsed),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                    isExpanded: true,
                        initialValue:
                            CommunityConfig.supportedLogLevels.contains(
                              p.consoleLogLevel,
                            )
                                ? p.consoleLogLevel
                                : 'info',
                        decoration: const InputDecoration(labelText: '日志级别'),
                        items: CommunityConfig.supportedLogLevels
                            .map(
                              (lvl) => DropdownMenuItem<String>(
                                value: lvl,
                                child: Text(lvl),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (v) {
                          if (v != null) {
                            widget.controller.updateProConfig(
                              p.copyWith(consoleLogLevel: v),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _proExtraArgsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Pro 内核附加参数',
                    hintText: '可选附加 easytier-core 参数',
                  ),
                  onChanged: (v) => widget.controller.updateProConfig(
                    p.copyWith(extraArgs: v),
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildTerracottaTab(BuildContext context) {
    final controller = widget.controller;
    final t = controller.terracottaConfig;
    final publicNodes = controller.terracottaPublicNodes;
    final preview = t.toRedactedCommandPreview(
      executable: controller.coreExecutableName,
      extraPublicNodes: controller.terracottaDynamicNodes,
    );

    return ListView(
      padding: const EdgeInsets.all(14),
      children: _staggerCards(<Widget>[
        _GroupCard(
          title: '陶瓦联机参数（Scaffolding 协议）',
          initiallyExpanded: true,
          children: <Widget>[
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                '仅 P2P 模式 (--p2p-only)',
                style: TextStyle(fontSize: 12.5),
              ),
              subtitle: const Text(
                '禁止通过中继节点转发游戏流量，仅允许直连打洞',
                style: TextStyle(fontSize: 11),
              ),
              value: t.p2pOnly,
              onChanged: (v) => controller.updateTerracottaConfig(
                t.copyWith(p2pOnly: v),
              ),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                '加入房间时局域网自动广播',
                style: TextStyle(fontSize: 12.5),
              ),
              subtitle: const Text(
                '通过 224.0.2.60:4445 广播，让 Minecraft 多人列表自动发现房间',
                style: TextStyle(fontSize: 11),
              ),
              value: t.enableLanBroadcast,
              onChanged: (v) => controller.updateTerracottaConfig(
                t.copyWith(enableLanBroadcast: v),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _tcRpcPortCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'RPC 管理端口',
                    ),
                    onChanged: (v) {
                      final parsed = int.tryParse(v.trim());
                      if (parsed != null) {
                        controller.updateTerracottaConfig(
                          t.copyWith(rpcPortalPort: parsed),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue:
                        CommunityConfig.supportedLogLevels.contains(
                          t.consoleLogLevel,
                        )
                        ? t.consoleLogLevel
                        : 'info',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: '控制台日志级别',
                    ),
                    items: CommunityConfig.supportedLogLevels
                        .map(
                          (level) => DropdownMenuItem<String>(
                            value: level,
                            child: Text(
                              level,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v == null) return;
                      controller.updateTerracottaConfig(
                        t.copyWith(consoleLogLevel: v),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tcExtraArgsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '附加启动参数 (Extra Args)',
                hintText: '可选，如 --disable-sym-hole-punching',
              ),
              onChanged: (v) => controller.updateTerracottaConfig(
                t.copyWith(extraArgs: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        '内置陶瓦公共节点（与 HMCL / 陶瓦官方统一，已锁定）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '同步 HMCL 节点列表',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.isRefreshingTerracottaNodes
                          ? null
                          : () => controller.refreshTerracottaPublicNodes(
                              forceRefresh: true,
                            ),
                      icon: controller.isRefreshingTerracottaNodes
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '同步源：${TerracottaConfig.hmclNodeListUrl}（只读，不可更改）',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final node in publicNodes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: SelectableText(
                            node,
                            style: const TextStyle(
                              fontFamily: AppTheme.monoFontFamily,
                              fontFamilyFallback: AppTheme.monoFontFallback,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '启动命令预览（密钥已脱敏）',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '复制命令',
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: preview));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制脱敏命令')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SelectableText(
                    preview,
                    style: const TextStyle(
                      fontFamily: AppTheme.monoFontFamily,
                      fontFamilyFallback: AppTheme.monoFontFallback,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(
            context,
          ).colorScheme.secondaryContainer.withValues(alpha: 0.55),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.verified_outlined,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '兼容 Terracotta / HMCL / PCL2 / ZalithLauncher2（Scaffolding 标准协议，内置节点与 HMCL 启动器统一且锁定只读）。'
                    '因默认启用 --no-tun，无需管理员提权即可直接联机。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildSystemTab(BuildContext context) {
    final s = widget.controller.settings;
    final binaries = widget.controller.binaries;
    final progress = widget.controller.downloadProgress;
    final platformTarget = widget.controller.platformTarget;
    final coreName = widget.controller.coreExecutableName;
    final cliName = widget.controller.cliExecutableName;
    final executableTypeGroups = platformTarget.isWindows
        ? const <XTypeGroup>[
            XTypeGroup(label: 'Executable', extensions: <String>['exe']),
          ]
        : const <XTypeGroup>[];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: _staggerCards(<Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'EasyTier 内核来源',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        platformTarget.displayLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<CoreBinarySource>(
                  segments: const <ButtonSegment<CoreBinarySource>>[
                    ButtonSegment(
                      value: CoreBinarySource.managed,
                      label: Text('内置托管下载'),
                    ),
                    ButtonSegment(
                      value: CoreBinarySource.custom,
                      label: Text('自定义本地路径'),
                    ),
                  ],
                  selected: <CoreBinarySource>{s.coreBinarySource},
                  onSelectionChanged: (selection) {
                    widget.controller.updateSettings(
                      s.copyWith(coreBinarySource: selection.first),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AnimatedSize(
                  duration: AppMotion.medium,
                  curve: AppMotion.emphasizedDecelerate,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.emphasizedDecelerate,
                    switchOutCurve: AppMotion.emphasizedAccelerate,
                    child: s.coreBinarySource == CoreBinarySource.managed
                        ? Column(
                            key: const ValueKey<CoreBinarySource>(
                              CoreBinarySource.managed,
                            ),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              DropdownButtonFormField<DownloadMirror>(
                                isExpanded: true,
                                initialValue: s.downloadMirror,
                                decoration: const InputDecoration(
                                  labelText: '下载镜像通道',
                                ),
                                items: DownloadMirror.values
                                    .map(
                                      (m) => DropdownMenuItem<DownloadMirror>(
                                        value: m,
                                        child: Text(
                                          m.label,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (v) {
                                  if (v != null) {
                                    widget.controller.updateSettings(
                                      s.copyWith(downloadMirror: v),
                                    );
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _preferredVersionCtrl,
                                decoration: const InputDecoration(
                                  labelText: '指定版本号 (留空自动获取最新)',
                                  hintText: '例如 v2.6.4',
                                ),
                                onChanged: (v) =>
                                    widget.controller.updateSettings(
                                      s.copyWith(preferredCoreVersion: v),
                                    ),
                              ),
                              const SizedBox(height: 10),
                              if (progress != null) ...<Widget>[
                                LinearProgressIndicator(
                                  value: progress.fraction,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${progress.stageMessage} (${formatByteCount(progress.downloadedBytes)})',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                const SizedBox(height: 8),
                              ],
                              FilledButton.icon(
                                onPressed:
                                    widget.controller.snapshot.phase.isBusy
                                    ? null
                                    : () => widget.controller.downloadCore(),
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  binaries?.isReady == true
                                      ? '重新下载 / 更新内核'
                                      : '立即下载内核',
                                ),
                              ),
                            ],
                          )
                        : Column(
                            key: const ValueKey<CoreBinarySource>(
                              CoreBinarySource.custom,
                            ),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: TextField(
                                      controller: _customCorePathCtrl,
                                      decoration: InputDecoration(
                                        labelText: '$coreName 路径',
                                      ),
                                      onChanged: (v) =>
                                          widget.controller.updateSettings(
                                            s.copyWith(customCorePath: v),
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () async {
                                      final picked = await openFile(
                                        acceptedTypeGroups:
                                            executableTypeGroups,
                                      );
                                      if (picked != null) {
                                        _customCorePathCtrl.text = picked.path;
                                        await widget.controller.updateSettings(
                                          s.copyWith(
                                            customCorePath: picked.path,
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text('浏览'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: TextField(
                                      controller: _customCliPathCtrl,
                                      decoration: InputDecoration(
                                        labelText: '$cliName 路径 (留空自动同目录匹配)',
                                      ),
                                      onChanged: (v) =>
                                          widget.controller.updateSettings(
                                            s.copyWith(customCliPath: v),
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () async {
                                      final picked = await openFile(
                                        acceptedTypeGroups:
                                            executableTypeGroups,
                                      );
                                      if (picked != null) {
                                        _customCliPathCtrl.text = picked.path;
                                        await widget.controller.updateSettings(
                                          s.copyWith(
                                            customCliPath: picked.path,
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text('浏览'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                if (binaries != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '版本：${widget.controller.coreVersion ?? '未检测到'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          platformTarget.isWindows
                              ? 'easytier-core: ${binaries.coreExists ? '已就绪' : '缺失'}  ·  '
                                    'easytier-cli: ${binaries.cliExists ? '已就绪' : '缺失'}  ·  '
                                    'wintun.dll: ${binaries.wintunExists ? '已就绪' : '未检测到'}'
                              : 'easytier-core: ${binaries.coreExists ? '已就绪' : '缺失'}  ·  '
                                    'easytier-cli: ${binaries.cliExists ? '已就绪' : '缺失'}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  '托盘、切换与外观行为',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                _compactSwitch(
                  '切换社区版 / Pro 版时自动重连',
                  s.autoReconnectOnSwitch,
                  (v) => widget.controller.updateSettings(
                    s.copyWith(autoReconnectOnSwitch: v),
                  ),
                ),
                _compactSwitch(
                  '关闭主窗口时最小化到系统托盘（常驻后台）',
                  s.minimizeToTrayOnClose,
                  (v) => widget.controller.updateSettings(
                    s.copyWith(minimizeToTrayOnClose: v),
                  ),
                ),
                _compactSwitch(
                  '启动应用时直接隐藏到托盘',
                  s.startMinimizedToTray,
                  (v) => widget.controller.updateSettings(
                    s.copyWith(startMinimizedToTray: v),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<AppThemePreference>(
                  isExpanded: true,
                  initialValue: s.themePreference,
                  decoration: const InputDecoration(labelText: '界面主题'),
                  items: AppThemePreference.values
                      .map(
                        (t) => DropdownMenuItem<AppThemePreference>(
                          value: t,
                          child: Text(t.label),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v != null) {
                      widget.controller.updateSettings(
                        s.copyWith(themePreference: v),
                      );
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Icon(
                      widget.controller.isElevated
                          ? Icons.verified_user_outlined
                          : Icons.admin_panel_settings_outlined,
                      size: 18,
                      color: widget.controller.isElevated
                          ? AppColors.communityAccent
                          : AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.controller.isElevated
                            ? '当前已具备管理员权限（${platformTarget.tunDriverLabel} 可正常创建）'
                            : '当前非管理员权限，${platformTarget.tunDriverLabel} 虚拟网卡创建可能失败',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (!widget.controller.isElevated)
                      TextButton(
                        onPressed: () => widget.controller.relaunchAsAdmin(),
                        child: const Text('提权重启'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  List<Widget> _staggerCards(List<Widget> items) {
    var cardIndex = 0;
    return items
        .map((widget) {
          if (widget is SizedBox) return widget;
          return StaggeredEntrance(index: cardIndex++, child: widget);
        })
        .toList(growable: false);
  }

  Widget _compactSwitch(
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile.adaptive(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontSize: 12.5)),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Text(
          title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        children: children,
      ),
    );
  }
}
