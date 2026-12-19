enum ClientEdition {
  community('community', '社区版', '社区'),
  pro('pro', 'Pro 版', 'Pro'),
  terracotta('terracotta', '陶瓦联机', '陶瓦');

  const ClientEdition(this.id, this.label, this.shortLabel);

  final String id;
  final String label;
  final String shortLabel;

  static ClientEdition fromId(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'pro' => ClientEdition.pro,
      'terracotta' => ClientEdition.terracotta,
      _ => ClientEdition.community,
    };
  }
}

enum ConnectionPhase {
  disconnected('未连接'),
  downloadingCore('下载内核中'),
  preparing('准备连接'),
  connecting('正在连接'),
  connected('已连接'),
  switching('正在切换'),
  disconnecting('正在断开'),
  error('连接异常');

  const ConnectionPhase(this.label);

  final String label;

  bool get isConnected => this == ConnectionPhase.connected;

  bool get isBusy =>
      this == ConnectionPhase.downloadingCore ||
      this == ConnectionPhase.preparing ||
      this == ConnectionPhase.connecting ||
      this == ConnectionPhase.switching ||
      this == ConnectionPhase.disconnecting;

  bool get isActive =>
      this == ConnectionPhase.downloadingCore ||
      this == ConnectionPhase.preparing ||
      this == ConnectionPhase.connecting ||
      this == ConnectionPhase.connected ||
      this == ConnectionPhase.switching;
}

class PeerInfo {
  const PeerInfo({
    required this.ipv4,
    this.cidr = '',
    this.hostname = '',
    this.cost = '',
    this.latencyMs,
    this.lossRate,
    this.rxBytes = 0,
    this.txBytes = 0,
    this.tunnelProto = '',
    this.natType = '',
    this.version = '',
    this.isLocal = false,
  });

  final String ipv4;
  final String cidr;
  final String hostname;
  final String cost;
  final double? latencyMs;
  final double? lossRate;
  final int rxBytes;
  final int txBytes;
  final String tunnelProto;
  final String natType;
  final String version;
  final bool isLocal;

  bool get isP2p {
    if (isLocal) return false;
    final lower = cost.trim().toLowerCase();
    return lower == 'p2p' || lower == 'direct' || lower == '1';
  }

  bool get isRelay {
    if (isLocal) return false;
    return !isP2p && cost.trim().isNotEmpty;
  }

  String get displayName {
    final host = hostname.trim();
    if (host.isNotEmpty) return host;
    if (ipv4.trim().isNotEmpty) return ipv4.trim();
    return '未知节点';
  }

  String get routeKindLabel {
    if (isLocal) return '本机';
    if (isP2p) return 'P2P';
    if (isRelay) return '中继';
    return cost.trim().isEmpty ? '未知' : cost.trim();
  }
}

class ConnectionSnapshot {
  const ConnectionSnapshot({
    required this.activeEdition,
    required this.phase,
    required this.statusMessage,
    this.errorDetail,
    this.virtualIpv4 = '',
    this.hostname = '',
    this.activeNetworkLabel = '',
    this.peers = const <PeerInfo>[],
    this.rxBytes = 0,
    this.txBytes = 0,
    this.rxRateBps = 0,
    this.txRateBps = 0,
    this.connectedSince,
    this.coreVersion,
  });

  factory ConnectionSnapshot.disconnected(
    ClientEdition edition, {
    String statusMessage = '未连接',
    String? coreVersion,
  }) {
    return ConnectionSnapshot(
      activeEdition: edition,
      phase: ConnectionPhase.disconnected,
      statusMessage: statusMessage,
      coreVersion: coreVersion,
    );
  }

  final ClientEdition activeEdition;
  final ConnectionPhase phase;
  final String statusMessage;
  final String? errorDetail;
  final String virtualIpv4;
  final String hostname;
  final String activeNetworkLabel;
  final List<PeerInfo> peers;
  final int rxBytes;
  final int txBytes;
  final double rxRateBps;
  final double txRateBps;
  final DateTime? connectedSince;
  final String? coreVersion;

  List<PeerInfo> get remotePeers =>
      peers.where((peer) => !peer.isLocal).toList(growable: false);

  int get p2pPeerCount => remotePeers.where((peer) => peer.isP2p).length;

  int get relayPeerCount => remotePeers.where((peer) => peer.isRelay).length;

  ConnectionSnapshot copyWith({
    ClientEdition? activeEdition,
    ConnectionPhase? phase,
    String? statusMessage,
    String? errorDetail,
    bool clearErrorDetail = false,
    String? virtualIpv4,
    String? hostname,
    String? activeNetworkLabel,
    List<PeerInfo>? peers,
    int? rxBytes,
    int? txBytes,
    double? rxRateBps,
    double? txRateBps,
    DateTime? connectedSince,
    bool clearConnectedSince = false,
    String? coreVersion,
  }) {
    return ConnectionSnapshot(
      activeEdition: activeEdition ?? this.activeEdition,
      phase: phase ?? this.phase,
      statusMessage: statusMessage ?? this.statusMessage,
      errorDetail: clearErrorDetail ? null : (errorDetail ?? this.errorDetail),
      virtualIpv4: virtualIpv4 ?? this.virtualIpv4,
      hostname: hostname ?? this.hostname,
      activeNetworkLabel: activeNetworkLabel ?? this.activeNetworkLabel,
      peers: peers ?? this.peers,
      rxBytes: rxBytes ?? this.rxBytes,
      txBytes: txBytes ?? this.txBytes,
      rxRateBps: rxRateBps ?? this.rxRateBps,
      txRateBps: txRateBps ?? this.txRateBps,
      connectedSince: clearConnectedSince
          ? null
          : (connectedSince ?? this.connectedSince),
      coreVersion: coreVersion ?? this.coreVersion,
    );
  }
}

enum LogLevel {
  debug('DEBUG'),
  info('INFO'),
  warn('WARN'),
  error('ERROR');

  const LogLevel(this.label);

  final String label;
}

class LogEntry {
  const LogEntry({
    required this.timestamp,
    required this.source,
    required this.level,
    required this.message,
  });

  final DateTime timestamp;
  final String source;
  final LogLevel level;
  final String message;

  String formatLine() {
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    final ss = timestamp.second.toString().padLeft(2, '0');
    return '[$hh:$mm:$ss][${level.label}][$source] $message';
  }
}
