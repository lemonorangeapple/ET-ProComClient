import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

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

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '节点与连接详情',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            actions: <Widget>[
              IconButton(
                tooltip: '立即刷新',
                onPressed: snapshot.phase == ConnectionPhase.connected
                    ? () => controller.pollOnceNow()
                    : null,
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SummaryHeader(snapshot: snapshot),
                const SizedBox(height: 12),
                Expanded(
                  child: ordered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.hub_outlined,
                                size: 40,
                                color: Theme.of(
                                  context,
                                ).colorScheme.outline,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                snapshot.phase.isConnected
                                    ? '暂未发现其他节点，请稍候...'
                                    : '当前未连接网络',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: ordered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            return _PeerCard(peer: ordered[index]);
                          },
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
    final accent = AppColors.accentFor(snapshot.activeEdition);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            _MetricCell(
              label: '本机虚拟 IP',
              value: snapshot.virtualIpv4.isEmpty ? '-' : snapshot.virtualIpv4,
              accent: accent,
            ),
            _MetricCell(
              label: '对等节点',
              value:
                  '${snapshot.remotePeers.length}（P2P ${snapshot.p2pPeerCount} / 中继 ${snapshot.relayPeerCount}）',
            ),
            _MetricCell(
              label: '累计流量',
              value:
                  '↓${formatByteCount(snapshot.rxBytes)} ↑${formatByteCount(snapshot.txBytes)}',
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
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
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
    final badgeColor = peer.isLocal
        ? AppColors.proAccent
        : peer.isP2p
        ? AppColors.communityAccent
        : AppColors.warning;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    peer.routeKindLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(6),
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
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          peer.ipv4.isEmpty ? '-' : peer.ipv4,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontFamily: 'Consolas',
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (peer.ipv4.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (!peer.isLocal && peer.latencyMs != null)
                  Text(
                    '${peer.latencyMs!.toStringAsFixed(1)} ms',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (!peer.isLocal && peer.lossRate != null) ...<Widget>[
                  const SizedBox(width: 10),
                  Text(
                    '丢包 ${peer.lossRate!.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: <Widget>[
                if (peer.tunnelProto.isNotEmpty)
                  _MetaChip('协议 ${peer.tunnelProto.toUpperCase()}'),
                if (peer.natType.isNotEmpty) _MetaChip('NAT ${peer.natType}'),
                if (!peer.isLocal)
                  _MetaChip(
                    '↓${formatByteCount(peer.rxBytes)} ↑${formatByteCount(peer.txBytes)}',
                  ),
                if (peer.version.isNotEmpty) _MetaChip('v${peer.version.replaceFirst(RegExp(r'^v'), '')}'),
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
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
