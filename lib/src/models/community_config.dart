import 'pro_models.dart';

class CommunityConfig {
  const CommunityConfig({
    this.networkName = '',
    this.networkSecret = '',
    this.peerUris = const <String>[defaultPublicPeerUri],
    this.dhcp = true,
    this.ipv4 = '',
    this.hostname = '',
    // Network & Routing
    this.instanceName = defaultInstanceName,
    this.devName = '',
    this.mtu,
    this.rpcPortalPort = defaultRpcPortalPort,
    this.listeners = const <String>[],
    this.noListener = false,
    this.externalNode = '',
    this.proxyNetworks = const <String>[],
    this.manualRoutes = const <String>[],
    this.exitNodes = const <String>[],
    this.enableExitNode = false,
    this.socks5Port,
    this.portForwards = const <String>[],
    // Transport & P2P
    this.defaultProtocol = '',
    this.latencyFirst = false,
    this.compression = 'none',
    this.enableKcpProxy = false,
    this.disableKcpInput = false,
    this.enableQuicProxy = false,
    this.disableQuicInput = false,
    this.quicListenPort,
    this.enableUdpFec = false,
    this.multiThread = false,
    this.multiThreadCount,
    this.disableP2p = false,
    this.p2pOnly = false,
    this.lazyP2p = false,
    this.needP2p = false,
    this.disableUdpHolePunching = false,
    this.disableTcpHolePunching = false,
    this.disableSymHolePunching = false,
    // Security, DNS & System
    this.disableEncryption = false,
    this.encryptionAlgorithm = '',
    this.privateMode = false,
    this.disableIpv6 = false,
    this.noTun = false,
    this.useSmoltcp = false,
    this.proxyForwardBySystem = false,
    this.acceptDns = false,
    this.tldDnsZone = '',
    this.bindDevice = true,
    this.stunServers = const <String>[],
    this.consoleLogLevel = 'info',
    this.extraArgs = '',
  });

  static const String defaultPublicPeerUri = 'tcp://public.easytier.top:11010';
  static const String defaultInstanceName = 'etpcc-community';
  static const int defaultRpcPortalPort = 15888;

  static const List<String> supportedProtocols = <String>[
    '',
    'tcp',
    'udp',
    'ws',
    'wss',
    'wg',
    'quic',
    'faketcp',
  ];

  static const List<String> supportedCompressions = <String>['none', 'zstd'];

  static const List<String> supportedEncryptionAlgorithms = <String>[
    '',
    'aes-gcm',
    'aes-gcm-256',
    'chacha20',
    'xor',
    'openssl-aes128-gcm',
    'openssl-aes256-gcm',
    'openssl-chacha20',
  ];

  static const List<String> supportedLogLevels = <String>[
    'off',
    'error',
    'warn',
    'info',
    'debug',
    'trace',
  ];

  final String networkName;
  final String networkSecret;
  final List<String> peerUris;
  final bool dhcp;
  final String ipv4;
  final String hostname;

  // Network & Routing
  final String instanceName;
  final String devName;
  final int? mtu;
  final int rpcPortalPort;
  final List<String> listeners;
  final bool noListener;
  final String externalNode;
  final List<String> proxyNetworks;
  final List<String> manualRoutes;
  final List<String> exitNodes;
  final bool enableExitNode;
  final int? socks5Port;
  final List<String> portForwards;

  // Transport & P2P
  final String defaultProtocol;
  final bool latencyFirst;
  final String compression;
  final bool enableKcpProxy;
  final bool disableKcpInput;
  final bool enableQuicProxy;
  final bool disableQuicInput;
  final int? quicListenPort;
  final bool enableUdpFec;
  final bool multiThread;
  final int? multiThreadCount;
  final bool disableP2p;
  final bool p2pOnly;
  final bool lazyP2p;
  final bool needP2p;
  final bool disableUdpHolePunching;
  final bool disableTcpHolePunching;
  final bool disableSymHolePunching;

  // Security, DNS & System
  final bool disableEncryption;
  final String encryptionAlgorithm;
  final bool privateMode;
  final bool disableIpv6;
  final bool noTun;
  final bool useSmoltcp;
  final bool proxyForwardBySystem;
  final bool acceptDns;
  final String tldDnsZone;
  final bool bindDevice;
  final List<String> stunServers;
  final String consoleLogLevel;
  final String extraArgs;

  int get advancedOptionCount {
    var count = 0;
    if (instanceName.trim().isNotEmpty &&
        instanceName.trim() != defaultInstanceName) {
      count++;
    }
    if (devName.trim().isNotEmpty) count++;
    if (mtu != null) count++;
    if (rpcPortalPort != defaultRpcPortalPort) count++;
    if (listeners.isNotEmpty) count++;
    if (noListener) count++;
    if (externalNode.trim().isNotEmpty) count++;
    if (proxyNetworks.isNotEmpty) count++;
    if (manualRoutes.isNotEmpty) count++;
    if (exitNodes.isNotEmpty) count++;
    if (enableExitNode) count++;
    if (socks5Port != null) count++;
    if (portForwards.isNotEmpty) count++;
    if (defaultProtocol.trim().isNotEmpty) count++;
    if (latencyFirst) count++;
    if (compression != 'none') count++;
    if (enableKcpProxy) count++;
    if (disableKcpInput) count++;
    if (enableQuicProxy) count++;
    if (disableQuicInput) count++;
    if (quicListenPort != null) count++;
    if (enableUdpFec) count++;
    if (multiThread) count++;
    if (multiThreadCount != null) count++;
    if (disableP2p) count++;
    if (p2pOnly) count++;
    if (lazyP2p) count++;
    if (needP2p) count++;
    if (disableUdpHolePunching) count++;
    if (disableTcpHolePunching) count++;
    if (disableSymHolePunching) count++;
    if (disableEncryption) count++;
    if (encryptionAlgorithm.trim().isNotEmpty) count++;
    if (privateMode) count++;
    if (disableIpv6) count++;
    if (noTun) count++;
    if (useSmoltcp) count++;
    if (proxyForwardBySystem) count++;
    if (acceptDns) count++;
    if (tldDnsZone.trim().isNotEmpty) count++;
    if (!bindDevice) count++;
    if (stunServers.isNotEmpty) count++;
    if (consoleLogLevel != 'info') count++;
    if (extraArgs.trim().isNotEmpty) count++;
    return count;
  }

  String? validate() {
    if (networkName.trim().isEmpty) {
      return '请填写网络名称';
    }
    if (!dhcp) {
      final ip = ipv4.trim();
      if (ip.isEmpty) {
        return '已关闭 DHCP，请填写静态虚拟 IPv4 地址（例如 10.144.144.1）';
      }
      if (!_isValidIpv4OrCidr(ip)) {
        return '虚拟 IPv4 地址格式无效：$ip';
      }
    }
    for (final raw in peerUris) {
      final uriText = raw.trim();
      if (uriText.isEmpty) continue;
      if (!_isValidPeerUri(uriText)) {
        return 'Peer URI 格式无效：$uriText（示例：tcp://public.easytier.top:11010）';
      }
    }
    if (rpcPortalPort < 1 || rpcPortalPort > 65535) {
      return 'RPC 端口必须在 1-65535 之间';
    }
    if (mtu != null && (mtu! < 576 || mtu! > 9000)) {
      return 'MTU 建议在 576-9000 之间';
    }
    if (socks5Port != null && (socks5Port! < 1 || socks5Port! > 65535)) {
      return 'SOCKS5 端口必须在 1-65535 之间';
    }
    if (quicListenPort != null &&
        (quicListenPort! < 0 || quicListenPort! > 65535)) {
      return 'QUIC 监听端口必须在 0-65535 之间';
    }
    if (multiThread && multiThreadCount != null && multiThreadCount! < 2) {
      return '多线程数量至少为 2';
    }
    return null;
  }

  List<String> toCliArguments() {
    final args = <String>[
      '--network-name',
      networkName.trim(),
    ];

    if (networkSecret.isNotEmpty) {
      args.addAll(['--network-secret', networkSecret]);
    }

    if (dhcp) {
      args.add('--dhcp');
    } else if (ipv4.trim().isNotEmpty) {
      args.addAll(['--ipv4', ipv4.trim()]);
    }

    for (final rawPeer in peerUris) {
      final peer = rawPeer.trim();
      if (peer.isNotEmpty) {
        args.addAll(['--peers', peer]);
      }
    }

    if (hostname.trim().isNotEmpty) {
      args.addAll(['--hostname', hostname.trim()]);
    }

    final resolvedInstance = instanceName.trim().isEmpty
        ? defaultInstanceName
        : instanceName.trim();
    args.addAll(['--instance-name', resolvedInstance]);
    args.addAll(['--rpc-portal', '127.0.0.1:$rpcPortalPort']);

    if (devName.trim().isNotEmpty) {
      args.addAll(['--dev-name', devName.trim()]);
    }
    if (mtu != null) {
      args.addAll(['--mtu', '$mtu']);
    }

    if (noListener) {
      args.add('--no-listener');
    } else {
      for (final rawListener in listeners) {
        final listener = rawListener.trim();
        if (listener.isNotEmpty) {
          args.addAll(['--listeners', listener]);
        }
      }
    }

    if (externalNode.trim().isNotEmpty) {
      args.addAll(['--external-node', externalNode.trim()]);
    }
    for (final cidr in proxyNetworks) {
      final trimmed = cidr.trim();
      if (trimmed.isNotEmpty) {
        args.addAll(['--proxy-networks', trimmed]);
      }
    }
    for (final route in manualRoutes) {
      final trimmed = route.trim();
      if (trimmed.isNotEmpty) {
        args.addAll(['--manual-routes', trimmed]);
      }
    }
    for (final exitNode in exitNodes) {
      final trimmed = exitNode.trim();
      if (trimmed.isNotEmpty) {
        args.addAll(['--exit-nodes', trimmed]);
      }
    }
    if (enableExitNode) args.add('--enable-exit-node');
    if (socks5Port != null) {
      args.addAll(['--socks5', '$socks5Port']);
    }
    for (final forward in portForwards) {
      final trimmed = forward.trim();
      if (trimmed.isNotEmpty) {
        args.addAll(['--port-forward', trimmed]);
      }
    }

    if (defaultProtocol.trim().isNotEmpty) {
      args.addAll(['--default-protocol', defaultProtocol.trim()]);
    }
    if (latencyFirst) args.add('--latency-first');
    if (compression.trim().isNotEmpty && compression.trim() != 'none') {
      args.addAll(['--compression', compression.trim()]);
    }
    if (enableKcpProxy) args.add('--enable-kcp-proxy');
    if (disableKcpInput) args.add('--disable-kcp-input');
    if (enableQuicProxy) args.add('--enable-quic-proxy');
    if (disableQuicInput) args.add('--disable-quic-input');
    if (quicListenPort != null) {
      args.addAll(['--quic-listen-port', '$quicListenPort']);
    }
    if (enableUdpFec) args.add('--enable-udp-fec');
    if (multiThread) {
      args.add('--multi-thread');
      if (multiThreadCount != null) {
        args.addAll(['--multi-thread-count', '$multiThreadCount']);
      }
    }
    if (disableP2p) args.add('--disable-p2p');
    if (p2pOnly) args.add('--p2p-only');
    if (lazyP2p) args.add('--lazy-p2p');
    if (needP2p) args.add('--need-p2p');
    if (disableUdpHolePunching) args.add('--disable-udp-hole-punching');
    if (disableTcpHolePunching) args.add('--disable-tcp-hole-punching');
    if (disableSymHolePunching) args.add('--disable-sym-hole-punching');

    if (disableEncryption) {
      args.add('--disable-encryption');
    } else if (encryptionAlgorithm.trim().isNotEmpty) {
      args.addAll(['--encryption-algorithm', encryptionAlgorithm.trim()]);
    }
    if (privateMode) args.add('--private-mode');
    if (disableIpv6) args.add('--disable-ipv6');
    if (noTun) args.add('--no-tun');
    if (useSmoltcp) args.add('--use-smoltcp');
    if (proxyForwardBySystem) args.add('--proxy-forward-by-system');
    if (acceptDns) {
      args.add('--accept-dns');
      if (tldDnsZone.trim().isNotEmpty) {
        args.addAll(['--tld-dns-zone', tldDnsZone.trim()]);
      }
    }
    if (!bindDevice) {
      args.add('--bind-device=false');
    }
    for (final stun in stunServers) {
      final trimmed = stun.trim();
      if (trimmed.isNotEmpty) {
        args.addAll(['--stun-servers', trimmed]);
      }
    }

    final level = consoleLogLevel.trim().isEmpty
        ? 'info'
        : consoleLogLevel.trim();
    args.addAll(['--console-log-level', level]);

    if (extraArgs.trim().isNotEmpty) {
      args.addAll(splitCommandArgs(extraArgs));
    }

    return args;
  }

  String toRedactedCommandPreview({String executable = 'easytier-core.exe'}) {
    final args = toCliArguments();
    final masked = <String>[];
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--network-secret' && i + 1 < args.length) {
        masked.add(arg);
        masked.add('******');
        i++;
      } else if (arg.startsWith('--network-secret=')) {
        masked.add('--network-secret=******');
      } else {
        masked.add(_quoteIfNeeded(redactSecretText(arg)));
      }
    }
    return '$executable ${masked.join(' ')}';
  }

  CommunityConfig copyWith({
    String? networkName,
    String? networkSecret,
    List<String>? peerUris,
    bool? dhcp,
    String? ipv4,
    String? hostname,
    String? instanceName,
    String? devName,
    int? mtu,
    bool clearMtu = false,
    int? rpcPortalPort,
    List<String>? listeners,
    bool? noListener,
    String? externalNode,
    List<String>? proxyNetworks,
    List<String>? manualRoutes,
    List<String>? exitNodes,
    bool? enableExitNode,
    int? socks5Port,
    bool clearSocks5Port = false,
    List<String>? portForwards,
    String? defaultProtocol,
    bool? latencyFirst,
    String? compression,
    bool? enableKcpProxy,
    bool? disableKcpInput,
    bool? enableQuicProxy,
    bool? disableQuicInput,
    int? quicListenPort,
    bool clearQuicListenPort = false,
    bool? enableUdpFec,
    bool? multiThread,
    int? multiThreadCount,
    bool clearMultiThreadCount = false,
    bool? disableP2p,
    bool? p2pOnly,
    bool? lazyP2p,
    bool? needP2p,
    bool? disableUdpHolePunching,
    bool? disableTcpHolePunching,
    bool? disableSymHolePunching,
    bool? disableEncryption,
    String? encryptionAlgorithm,
    bool? privateMode,
    bool? disableIpv6,
    bool? noTun,
    bool? useSmoltcp,
    bool? proxyForwardBySystem,
    bool? acceptDns,
    String? tldDnsZone,
    bool? bindDevice,
    List<String>? stunServers,
    String? consoleLogLevel,
    String? extraArgs,
  }) {
    return CommunityConfig(
      networkName: networkName ?? this.networkName,
      networkSecret: networkSecret ?? this.networkSecret,
      peerUris: peerUris ?? this.peerUris,
      dhcp: dhcp ?? this.dhcp,
      ipv4: ipv4 ?? this.ipv4,
      hostname: hostname ?? this.hostname,
      instanceName: instanceName ?? this.instanceName,
      devName: devName ?? this.devName,
      mtu: clearMtu ? null : (mtu ?? this.mtu),
      rpcPortalPort: rpcPortalPort ?? this.rpcPortalPort,
      listeners: listeners ?? this.listeners,
      noListener: noListener ?? this.noListener,
      externalNode: externalNode ?? this.externalNode,
      proxyNetworks: proxyNetworks ?? this.proxyNetworks,
      manualRoutes: manualRoutes ?? this.manualRoutes,
      exitNodes: exitNodes ?? this.exitNodes,
      enableExitNode: enableExitNode ?? this.enableExitNode,
      socks5Port: clearSocks5Port ? null : (socks5Port ?? this.socks5Port),
      portForwards: portForwards ?? this.portForwards,
      defaultProtocol: defaultProtocol ?? this.defaultProtocol,
      latencyFirst: latencyFirst ?? this.latencyFirst,
      compression: compression ?? this.compression,
      enableKcpProxy: enableKcpProxy ?? this.enableKcpProxy,
      disableKcpInput: disableKcpInput ?? this.disableKcpInput,
      enableQuicProxy: enableQuicProxy ?? this.enableQuicProxy,
      disableQuicInput: disableQuicInput ?? this.disableQuicInput,
      quicListenPort: clearQuicListenPort
          ? null
          : (quicListenPort ?? this.quicListenPort),
      enableUdpFec: enableUdpFec ?? this.enableUdpFec,
      multiThread: multiThread ?? this.multiThread,
      multiThreadCount: clearMultiThreadCount
          ? null
          : (multiThreadCount ?? this.multiThreadCount),
      disableP2p: disableP2p ?? this.disableP2p,
      p2pOnly: p2pOnly ?? this.p2pOnly,
      lazyP2p: lazyP2p ?? this.lazyP2p,
      needP2p: needP2p ?? this.needP2p,
      disableUdpHolePunching:
          disableUdpHolePunching ?? this.disableUdpHolePunching,
      disableTcpHolePunching:
          disableTcpHolePunching ?? this.disableTcpHolePunching,
      disableSymHolePunching:
          disableSymHolePunching ?? this.disableSymHolePunching,
      disableEncryption: disableEncryption ?? this.disableEncryption,
      encryptionAlgorithm: encryptionAlgorithm ?? this.encryptionAlgorithm,
      privateMode: privateMode ?? this.privateMode,
      disableIpv6: disableIpv6 ?? this.disableIpv6,
      noTun: noTun ?? this.noTun,
      useSmoltcp: useSmoltcp ?? this.useSmoltcp,
      proxyForwardBySystem: proxyForwardBySystem ?? this.proxyForwardBySystem,
      acceptDns: acceptDns ?? this.acceptDns,
      tldDnsZone: tldDnsZone ?? this.tldDnsZone,
      bindDevice: bindDevice ?? this.bindDevice,
      stunServers: stunServers ?? this.stunServers,
      consoleLogLevel: consoleLogLevel ?? this.consoleLogLevel,
      extraArgs: extraArgs ?? this.extraArgs,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'network_name': networkName,
      'network_secret': networkSecret,
      'peer_uris': peerUris,
      'dhcp': dhcp,
      'ipv4': ipv4,
      'hostname': hostname,
      'instance_name': instanceName,
      'dev_name': devName,
      'mtu': mtu,
      'rpc_portal_port': rpcPortalPort,
      'listeners': listeners,
      'no_listener': noListener,
      'external_node': externalNode,
      'proxy_networks': proxyNetworks,
      'manual_routes': manualRoutes,
      'exit_nodes': exitNodes,
      'enable_exit_node': enableExitNode,
      'socks5_port': socks5Port,
      'port_forwards': portForwards,
      'default_protocol': defaultProtocol,
      'latency_first': latencyFirst,
      'compression': compression,
      'enable_kcp_proxy': enableKcpProxy,
      'disable_kcp_input': disableKcpInput,
      'enable_quic_proxy': enableQuicProxy,
      'disable_quic_input': disableQuicInput,
      'quic_listen_port': quicListenPort,
      'enable_udp_fec': enableUdpFec,
      'multi_thread': multiThread,
      'multi_thread_count': multiThreadCount,
      'disable_p2p': disableP2p,
      'p2p_only': p2pOnly,
      'lazy_p2p': lazyP2p,
      'need_p2p': needP2p,
      'disable_udp_hole_punching': disableUdpHolePunching,
      'disable_tcp_hole_punching': disableTcpHolePunching,
      'disable_sym_hole_punching': disableSymHolePunching,
      'disable_encryption': disableEncryption,
      'encryption_algorithm': encryptionAlgorithm,
      'private_mode': privateMode,
      'disable_ipv6': disableIpv6,
      'no_tun': noTun,
      'use_smoltcp': useSmoltcp,
      'proxy_forward_by_system': proxyForwardBySystem,
      'accept_dns': acceptDns,
      'tld_dns_zone': tldDnsZone,
      'bind_device': bindDevice,
      'stun_servers': stunServers,
      'console_log_level': consoleLogLevel,
      'extra_args': extraArgs,
    };
  }

  factory CommunityConfig.fromJson(Map<String, dynamic> json) {
    return CommunityConfig(
      networkName: json['network_name']?.toString() ?? '',
      networkSecret: json['network_secret']?.toString() ?? '',
      peerUris: _readStringList(
        json['peer_uris'],
        fallback: const <String>[defaultPublicPeerUri],
      ),
      dhcp: json['dhcp'] is bool ? json['dhcp'] as bool : true,
      ipv4: json['ipv4']?.toString() ?? '',
      hostname: json['hostname']?.toString() ?? '',
      instanceName: json['instance_name']?.toString() ?? defaultInstanceName,
      devName: json['dev_name']?.toString() ?? '',
      mtu: _readInt(json['mtu']),
      rpcPortalPort: _readInt(json['rpc_portal_port']) ?? defaultRpcPortalPort,
      listeners: _readStringList(json['listeners']),
      noListener: json['no_listener'] == true,
      externalNode: json['external_node']?.toString() ?? '',
      proxyNetworks: _readStringList(json['proxy_networks']),
      manualRoutes: _readStringList(json['manual_routes']),
      exitNodes: _readStringList(json['exit_nodes']),
      enableExitNode: json['enable_exit_node'] == true,
      socks5Port: _readInt(json['socks5_port']),
      portForwards: _readStringList(json['port_forwards']),
      defaultProtocol: json['default_protocol']?.toString() ?? '',
      latencyFirst: json['latency_first'] == true,
      compression: json['compression']?.toString() ?? 'none',
      enableKcpProxy: json['enable_kcp_proxy'] == true,
      disableKcpInput: json['disable_kcp_input'] == true,
      enableQuicProxy: json['enable_quic_proxy'] == true,
      disableQuicInput: json['disable_quic_input'] == true,
      quicListenPort: _readInt(json['quic_listen_port']),
      enableUdpFec: json['enable_udp_fec'] == true,
      multiThread: json['multi_thread'] == true,
      multiThreadCount: _readInt(json['multi_thread_count']),
      disableP2p: json['disable_p2p'] == true,
      p2pOnly: json['p2p_only'] == true,
      lazyP2p: json['lazy_p2p'] == true,
      needP2p: json['need_p2p'] == true,
      disableUdpHolePunching: json['disable_udp_hole_punching'] == true,
      disableTcpHolePunching: json['disable_tcp_hole_punching'] == true,
      disableSymHolePunching: json['disable_sym_hole_punching'] == true,
      disableEncryption: json['disable_encryption'] == true,
      encryptionAlgorithm: json['encryption_algorithm']?.toString() ?? '',
      privateMode: json['private_mode'] == true,
      disableIpv6: json['disable_ipv6'] == true,
      noTun: json['no_tun'] == true,
      useSmoltcp: json['use_smoltcp'] == true,
      proxyForwardBySystem: json['proxy_forward_by_system'] == true,
      acceptDns: json['accept_dns'] == true,
      tldDnsZone: json['tld_dns_zone']?.toString() ?? '',
      bindDevice: json['bind_device'] is bool
          ? json['bind_device'] as bool
          : true,
      stunServers: _readStringList(json['stun_servers']),
      consoleLogLevel: json['console_log_level']?.toString() ?? 'info',
      extraArgs: json['extra_args']?.toString() ?? '',
    );
  }

  static List<String> splitCommandArgs(String input) {
    final result = <String>[];
    final current = StringBuffer();
    String? quote;
    var escaping = false;

    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (escaping) {
        current.write(ch);
        escaping = false;
        continue;
      }
      if (ch == '\\' && quote != "'") {
        // Preserve Windows paths like C:\foo unless escaping quote/backslash
        if (i + 1 < input.length &&
            (input[i + 1] == '"' ||
                input[i + 1] == "'" ||
                input[i + 1] == '\\')) {
          escaping = true;
          continue;
        }
        current.write(ch);
        continue;
      }
      if (quote != null) {
        if (ch == quote) {
          quote = null;
        } else {
          current.write(ch);
        }
        continue;
      }
      if (ch == '"' || ch == "'") {
        quote = ch;
        continue;
      }
      if (ch.trim().isEmpty) {
        if (current.isNotEmpty) {
          result.add(current.toString());
          current.clear();
        }
        continue;
      }
      current.write(ch);
    }

    if (current.isNotEmpty) {
      result.add(current.toString());
    }
    return result;
  }

  static List<String> parseLineSeparatedItems(String text) {
    return text
        .split(RegExp(r'[\r\n,]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  static bool _isValidPeerUri(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
      return false;
    }
    const allowedSchemes = <String>{
      'tcp',
      'udp',
      'wg',
      'ws',
      'wss',
      'quic',
      'faketcp',
      'ring',
      'txt',
      'srv',
    };
    return allowedSchemes.contains(uri.scheme.toLowerCase());
  }

  static bool _isValidIpv4OrCidr(String value) {
    final parts = value.split('/');
    if (parts.length > 2) return false;
    final octets = parts[0].split('.');
    if (octets.length != 4) return false;
    for (final o in octets) {
      final num = int.tryParse(o);
      if (num == null || num < 0 || num > 255) return false;
    }
    if (parts.length == 2) {
      final prefix = int.tryParse(parts[1]);
      if (prefix == null || prefix < 1 || prefix > 32) return false;
    }
    return true;
  }

  static List<String> _readStringList(
    Object? raw, {
    List<String> fallback = const <String>[],
  }) {
    if (raw is List<dynamic>) {
      return raw
          .map((item) => item?.toString().trim() ?? '')
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    return fallback;
  }

  static int? _readInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String && raw.trim().isNotEmpty) {
      return int.tryParse(raw.trim());
    }
    return null;
  }

  static String _quoteIfNeeded(String token) {
    if (token.isEmpty || token.contains(' ') || token.contains('\t')) {
      return '"$token"';
    }
    return token;
  }
}
