import 'dart:math';

import 'community_config.dart';
import 'pro_models.dart';

enum TerracottaRole {
  host('host', '创建房间（房主）', '房主'),
  guest('guest', '加入房间（房客）', '房客');

  const TerracottaRole(this.id, this.label, this.shortLabel);

  final String id;
  final String label;
  final String shortLabel;

  static TerracottaRole fromId(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'guest' => TerracottaRole.guest,
      _ => TerracottaRole.host,
    };
  }
}

class TerracottaRoom {
  const TerracottaRoom({
    required this.code,
    required this.networkName,
    required this.networkSecret,
    required this.seed,
  });

  static const String alphabet = '0123456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const String hostHostnamePrefix = 'scaffolding-mc-server-';
  static const int _codeBodyLength = 16;
  static const int _fullCodeLength = 21; // U/XXXX-XXXX-XXXX-XXXX
  static final BigInt _base = BigInt.from(34);
  static final BigInt _modulus = _base.pow(_codeBodyLength);
  static final BigInt _seven = BigInt.from(7);

  final String code;
  final String networkName;
  final String networkSecret;
  final BigInt seed;

  static int? _lookupChar(int codeUnit) {
    final normalized = switch (codeUnit) {
      0x49 /* I */ => 0x31 /* 1 */,
      0x4F /* O */ => 0x30 /* 0 */,
      _ => codeUnit,
    };
    for (var i = 0; i < alphabet.length; i++) {
      if (alphabet.codeUnitAt(i) == normalized) {
        return i;
      }
    }
    return null;
  }

  static TerracottaRoom create({Random? random}) {
    final rng = random ?? Random.secure();
    var raw = BigInt.zero;
    for (var i = 0; i < 16; i++) {
      raw = (raw << 8) | BigInt.from(rng.nextInt(256));
    }
    var value = raw % _modulus;
    value = value - (value % _seven);
    return _fromValue(value);
  }

  static TerracottaRoom? tryParse(String raw) {
    final upper = raw.toUpperCase();
    if (upper.length < _fullCodeLength) return null;

    for (var start = 0; start <= upper.length - _fullCodeLength; start++) {
      if (upper.codeUnitAt(start) != 0x55 /* U */ ||
          upper.codeUnitAt(start + 1) != 0x2F /* / */) {
        continue;
      }

      var value = BigInt.zero;
      var valid = true;
      for (var i = 18; i >= 0; i--) {
        final cu = upper.codeUnitAt(start + 2 + i);
        if (i == 4 || i == 9 || i == 14) {
          if (cu != 0x2D /* - */) {
            valid = false;
            break;
          }
        } else {
          final digit = _lookupChar(cu);
          if (digit == null) {
            valid = false;
            break;
          }
          value = value * _base + BigInt.from(digit);
        }
      }

      if (valid && value % _seven == BigInt.zero) {
        return _fromValue(value);
      }
    }
    return null;
  }

  static TerracottaRoom _fromValue(BigInt initial) {
    final codeBuf = StringBuffer('U/');
    final netBuf = StringBuffer('scaffolding-mc-');
    final secretBuf = StringBuffer();

    var value = initial;
    for (var i = 0; i < _codeBodyLength; i++) {
      final remainder = (value % _base).toInt();
      value = value ~/ _base;
      final ch = alphabet[remainder];

      if (i == 4 || i == 8 || i == 12) {
        codeBuf.write('-');
      }
      codeBuf.write(ch);

      if (i < 8) {
        if (i == 4) netBuf.write('-');
        netBuf.write(ch);
      } else {
        if (i == 12) secretBuf.write('-');
        secretBuf.write(ch);
      }
    }

    return TerracottaRoom(
      code: codeBuf.toString(),
      networkName: netBuf.toString(),
      networkSecret: secretBuf.toString(),
      seed: initial,
    );
  }

  static int? parseScaffoldingPortFromHostname(String hostname) {
    final trimmed = hostname.trim();
    if (!trimmed.startsWith(hostHostnamePrefix)) return null;
    final portText = trimmed.substring(hostHostnamePrefix.length);
    final port = int.tryParse(portText);
    if (port == null || port <= 1024 || port > 65535) return null;
    return port;
  }
}

class TerracottaPlayerProfile {
  const TerracottaPlayerProfile({
    required this.machineId,
    required this.name,
    required this.vendor,
    required this.kind,
  });

  final String machineId;
  final String name;
  final String vendor;
  final String kind; // 'HOST' | 'GUEST' | 'LOCAL'

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'machine_id': machineId,
      'name': name,
      'vendor': vendor,
      'kind': kind,
    };
  }

  factory TerracottaPlayerProfile.fromJson(Map<String, dynamic> json) {
    return TerracottaPlayerProfile(
      machineId: json['machine_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      vendor: json['vendor']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'GUEST',
    );
  }
}

class DiscoveredLanWorld {
  const DiscoveredLanWorld({required this.port, required this.motd});

  final int port;
  final String motd;
}

class TerracottaRuntimeState {
  const TerracottaRuntimeState({
    this.activeRoomCode = '',
    this.activeRole,
    this.scaffoldingPort,
    this.remoteMcPort,
    this.localJoinAddress = '',
    this.profiles = const <TerracottaPlayerProfile>[],
    this.isScanningLan = false,
    this.discoveredLanWorlds = const <DiscoveredLanWorld>[],
  });

  const TerracottaRuntimeState.idle() : this();

  final String activeRoomCode;
  final TerracottaRole? activeRole;
  final int? scaffoldingPort;
  final int? remoteMcPort;
  final String localJoinAddress;
  final List<TerracottaPlayerProfile> profiles;
  final bool isScanningLan;
  final List<DiscoveredLanWorld> discoveredLanWorlds;

  TerracottaRuntimeState copyWith({
    String? activeRoomCode,
    TerracottaRole? activeRole,
    bool clearActiveRole = false,
    int? scaffoldingPort,
    bool clearScaffoldingPort = false,
    int? remoteMcPort,
    bool clearRemoteMcPort = false,
    String? localJoinAddress,
    List<TerracottaPlayerProfile>? profiles,
    bool? isScanningLan,
    List<DiscoveredLanWorld>? discoveredLanWorlds,
  }) {
    return TerracottaRuntimeState(
      activeRoomCode: activeRoomCode ?? this.activeRoomCode,
      activeRole: clearActiveRole ? null : (activeRole ?? this.activeRole),
      scaffoldingPort: clearScaffoldingPort
          ? null
          : (scaffoldingPort ?? this.scaffoldingPort),
      remoteMcPort: clearRemoteMcPort
          ? null
          : (remoteMcPort ?? this.remoteMcPort),
      localJoinAddress: localJoinAddress ?? this.localJoinAddress,
      profiles: profiles ?? this.profiles,
      isScanningLan: isScanningLan ?? this.isScanningLan,
      discoveredLanWorlds: discoveredLanWorlds ?? this.discoveredLanWorlds,
    );
  }
}

class TerracottaConfig {
  const TerracottaConfig({
    this.role = TerracottaRole.host,
    this.roomCode = '',
    this.playerName = '',
    this.hostPort = defaultMcPort,
    this.p2pOnly = true,
    this.enableLanBroadcast = true,
    this.rpcPortalPort = defaultRpcPortalPort,
    this.consoleLogLevel = 'info',
    this.extraArgs = '',
  });

  static const int defaultMcPort = 25565;
  static const int defaultRpcPortalPort = 15890;
  static const String hostVirtualIpv4 = '10.144.144.1';

  /// HMCL dynamic Terracotta node list endpoint (same schema as TerracottaNodeList.java).
  static const String hmclNodeListUrl = 'https://terracotta.glavo.site/nodes';

  /// Official Terracotta / PCL built-in public nodes (locked, read-only).
  static const List<String> builtinPublicNodes = <String>[
    'tcp://public.easytier.top:11010',
    'tcp://public2.easytier.cn:54321',
    'https://etnode.zkitefly.eu.org/node1',
    'https://etnode.zkitefly.eu.org/node2',
  ];

  /// Merges dynamic HMCL nodes first, followed by built-in fallback nodes, deduplicated.
  static List<String> mergePublicNodes(Iterable<String> dynamicNodes) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in dynamicNodes) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    for (final node in builtinPublicNodes) {
      if (seen.add(node)) {
        result.add(node);
      }
    }
    return List<String>.unmodifiable(result);
  }

  final TerracottaRole role;
  final String roomCode;
  final String playerName;
  final int hostPort;
  final bool p2pOnly;
  final bool enableLanBroadcast;
  final int rpcPortalPort;
  final String consoleLogLevel;
  final String extraArgs;

  String? validate() {
    if (role == TerracottaRole.guest) {
      if (TerracottaRoom.tryParse(roomCode) == null) {
        return '请输入有效的陶瓦房间邀请码（格式：U/XXXX-XXXX-XXXX-XXXX）';
      }
    } else {
      if (roomCode.trim().isNotEmpty &&
          TerracottaRoom.tryParse(roomCode) == null) {
        return '固定邀请码格式无效（请留空自动生成，或填写 U/XXXX-XXXX-XXXX-XXXX）';
      }
      if (hostPort < 1 || hostPort > 65535) {
        return 'Minecraft 服务器端口必须在 1-65535 之间';
      }
    }

    if (rpcPortalPort < 1 || rpcPortalPort > 65535) {
      return 'RPC 端口必须在 1-65535 之间';
    }
    return null;
  }

  List<String> _buildCommonArguments(
    TerracottaRoom room, {
    List<String> extraPublicNodes = const <String>[],
  }) {
    final level = consoleLogLevel.trim().isEmpty
        ? 'info'
        : consoleLogLevel.trim();
    final args = <String>[
      '--network-name',
      room.networkName,
      '--network-secret',
      room.networkSecret,
    ];

    for (final node in mergePublicNodes(extraPublicNodes)) {
      args.addAll(<String>['--peers', node]);
    }

    args.addAll(<String>[
      '--no-tun',
      '--compression=zstd',
      '--multi-thread',
      '--latency-first',
      '--enable-kcp-proxy',
      '-l',
      'udp://0.0.0.0:0',
      '-l',
      'tcp://0.0.0.0:0',
      '--rpc-portal',
      '127.0.0.1:$rpcPortalPort',
      '--console-log-level',
      level,
    ]);

    if (p2pOnly) {
      args.add('--p2p-only');
    }

    return args;
  }

  List<String> buildHostCoreArguments({
    required TerracottaRoom room,
    required int scaffoldingPort,
    List<String> extraPublicNodes = const <String>[],
  }) {
    final args = _buildCommonArguments(
      room,
      extraPublicNodes: extraPublicNodes,
    );
    args.addAll(<String>[
      '--hostname',
      '${TerracottaRoom.hostHostnamePrefix}$scaffoldingPort',
      '--ipv4',
      hostVirtualIpv4,
      '--tcp-whitelist=$scaffoldingPort',
      '--tcp-whitelist=$hostPort',
      '--udp-whitelist=$hostPort',
    ]);
    if (extraArgs.trim().isNotEmpty) {
      args.addAll(CommunityConfig.splitCommandArgs(extraArgs));
    }
    return args;
  }

  List<String> buildGuestCoreArguments({
    required TerracottaRoom room,
    List<String> extraPublicNodes = const <String>[],
  }) {
    final args = _buildCommonArguments(
      room,
      extraPublicNodes: extraPublicNodes,
    );
    args.addAll(<String>[
      '--dhcp',
      '--tcp-whitelist=0',
      '--udp-whitelist=0',
    ]);
    if (extraArgs.trim().isNotEmpty) {
      args.addAll(CommunityConfig.splitCommandArgs(extraArgs));
    }
    return args;
  }

  String toRedactedCommandPreview({
    String executable = 'easytier-core.exe',
    List<String> extraPublicNodes = const <String>[],
  }) {
    final room =
        TerracottaRoom.tryParse(roomCode) ??
        TerracottaRoom(
          code: 'U/XXXX-XXXX-XXXX-XXXX',
          networkName: 'scaffolding-mc-XXXX-XXXX',
          networkSecret: 'XXXX-XXXX',
          seed: BigInt.zero,
        );
    final args = role == TerracottaRole.host
        ? buildHostCoreArguments(
            room: room,
            scaffoldingPort: 33768,
            extraPublicNodes: extraPublicNodes,
          )
        : buildGuestCoreArguments(
            room: room,
            extraPublicNodes: extraPublicNodes,
          );
    final raw = <String>[
      executable,
      ...args.map(_quoteIfNeeded),
    ].join(' ');
    return redactSecretText(raw);
  }

  TerracottaConfig copyWith({
    TerracottaRole? role,
    String? roomCode,
    String? playerName,
    int? hostPort,
    bool? p2pOnly,
    bool? enableLanBroadcast,
    int? rpcPortalPort,
    String? consoleLogLevel,
    String? extraArgs,
  }) {
    return TerracottaConfig(
      role: role ?? this.role,
      roomCode: roomCode ?? this.roomCode,
      playerName: playerName ?? this.playerName,
      hostPort: hostPort ?? this.hostPort,
      p2pOnly: p2pOnly ?? this.p2pOnly,
      enableLanBroadcast: enableLanBroadcast ?? this.enableLanBroadcast,
      rpcPortalPort: rpcPortalPort ?? this.rpcPortalPort,
      consoleLogLevel: consoleLogLevel ?? this.consoleLogLevel,
      extraArgs: extraArgs ?? this.extraArgs,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'role': role.id,
      'room_code': roomCode,
      'player_name': playerName,
      'host_port': hostPort,
      'p2p_only': p2pOnly,
      'enable_lan_broadcast': enableLanBroadcast,
      'rpc_portal_port': rpcPortalPort,
      'console_log_level': consoleLogLevel,
      'extra_args': extraArgs,
    };
  }

  factory TerracottaConfig.fromJson(Map<String, dynamic> json) {
    final rawPort = json['host_port'];
    final parsedHostPort = rawPort is num
        ? rawPort.toInt()
        : int.tryParse(rawPort?.toString() ?? '') ?? defaultMcPort;
    final rawRpc = json['rpc_portal_port'];
    final parsedRpc = rawRpc is num
        ? rawRpc.toInt()
        : int.tryParse(rawRpc?.toString() ?? '') ?? defaultRpcPortalPort;

    return TerracottaConfig(
      role: TerracottaRole.fromId(json['role']?.toString()),
      roomCode: json['room_code']?.toString() ?? '',
      playerName: json['player_name']?.toString() ?? '',
      hostPort: parsedHostPort,
      p2pOnly: json['p2p_only'] is bool ? json['p2p_only'] as bool : true,
      enableLanBroadcast: json['enable_lan_broadcast'] is bool
          ? json['enable_lan_broadcast'] as bool
          : true,
      rpcPortalPort: parsedRpc,
      consoleLogLevel: json['console_log_level']?.toString() ?? 'info',
      extraArgs: json['extra_args']?.toString() ?? '',
    );
  }

  static String _quoteIfNeeded(String token) {
    if (token.isEmpty || token.contains(' ') || token.contains('\t')) {
      return '"$token"';
    }
    return token;
  }
}
