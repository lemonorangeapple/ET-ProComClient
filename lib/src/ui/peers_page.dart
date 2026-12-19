import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

class PeersPage extends StatelessWidget {
  const PeersPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        final peers = snapshot.peers;
        final local = peers.where((p) => p.isLocal).toList(growable: false);
        final remotes = peers.where((p) => !p.isLocal).toList(growable: false);
        final ordered = <PeerInfo>[...local, ...remotes];

        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '节点与连接详情',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            actions: <Widget>[
              IconButton.filledTonal(
                tooltip: '立即刷新',
                style: IconButton.styleFrom(
                  backgroundColor: scheme.surfaceContainerHigh,
                  foregroundColor: scheme.onSurfaceVariant,
                  minimumSize: const Size(36, 36),
                  fixedSize: const Size(36, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                onPressed: snapshot.phase == ConnectionPhase.connected
                    ? () => controller.pollOnceNow()
                    : null,
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                StaggeredEntrance(
                  index: 0,
                  child: _SummaryHeader(snapshot: snapshot),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.medium,
                    switchInCurve: AppMotion.emphasizedDecelerate,
                    switchOutCurve: AppMotion.emphasizedAccelerate,
                    child: ordered.isEmpty
                        ? Center(
                            key: const ValueKey<String>('empty'),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Icon(
                                    Icons.hub_outlined,
                                    size: 30,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  snapshot.phase.isConnected
                                      ? '暂未发现其他节点，请稍候...'
                                      : '当前未连接网络',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            key: const ValueKey<String>('list'),
                            itemCount: ordered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              return StaggeredEntrance(
                                index: index + 1,
                                child: _PeerCard(peer: ordered[index]),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.snapshot});

  final ConnectionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            _MetricCell(
              label: '本机虚拟 IP',
              value: snapshot.virtualIpv4.isEmpty ? '-' : snapshot.virtualIpv4,
              accent: scheme.primary,
            ),
            _MetricCell(
              label: '对等节点',
              value:
                  '${snapshot.remotePeers.length}（P2P ${snapshot.p2pPeerCount} / 中继 ${snapshot.relayPeerCount}）',
              accent: scheme.onPrimaryContainer,
            ),
            _MetricCell(
              label: '累计流量',
              value:
                  '↓${formatByteCount(snapshot.rxBytes)} ↑${formatByteCount(snapshot.txBytes)}',
              accent: scheme.onPrimaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.label, required this.value, this.accent});

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.78),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _PeerCard extends StatelessWidget {
  const _PeerCard({required this.peer});

  final PeerInfo peer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badgeBg = peer.isLocal
        ? scheme.primaryContainer
        : peer.isP2p
        ? scheme.secondaryContainer
        : scheme.tertiaryContainer;
    final badgeFg = peer.isLocal
        ? scheme.onPrimaryContainer
        : peer.isP2p
        ? scheme.onSecondaryContainer
        : scheme.onTertiaryContainer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    peer.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    peer.routeKindLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Material(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: peer.ipv4.isEmpty
                        ? null
                        : () async {
                            await Clipboard.setData(
                              ClipboardData(text: peer.ipv4),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('已复制 IP：${peer.ipv4}'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            peer.ipv4.isEmpty ? '-' : peer.ipv4,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: AppTheme.monoFontFamily,
                              fontFamilyFallback: AppTheme.monoFontFallback,
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (peer.ipv4.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.copy_rounded,
                              size: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (!peer.isLocal && peer.latencyMs != null)
                  Text(
                    '${peer.latencyMs!.toStringAsFixed(1)} ms',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                if (!peer.isLocal && peer.lossRate != null) ...<Widget>[
                  const SizedBox(width: 10),
                  Text(
                    '丢包 ${peer.lossRate!.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (peer.tunnelProto.isNotEmpty)
                  _MetaChip('协议 ${peer.tunnelProto.toUpperCase()}'),
                if (peer.natType.isNotEmpty) _MetaChip('NAT ${peer.natType}'),
                if (!peer.isLocal)
                  _MetaChip(
                    '↓${formatByteCount(peer.rxBytes)} ↑${formatByteCount(peer.txBytes)}',
                  ),
                if (peer.version.isNotEmpty)
                  _MetaChip('v${peer.version.replaceFirst(RegExp(r'^v'), '')}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
