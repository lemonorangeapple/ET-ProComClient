import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/app_mode.dart';

typedef CoreCliExecutor =
    Future<ProcessResult> Function(String executable, List<String> arguments);

class CorePollResult {
  const CorePollResult({
    required this.peers,
    required this.virtualIpv4,
    required this.hostname,
    required this.rxBytes,
    required this.txBytes,
    required this.rxRateBps,
    required this.txRateBps,
  });

  final List<PeerInfo> peers;
  final String virtualIpv4;
  final String hostname;
  final int rxBytes;
  final int txBytes;
  final double rxRateBps;
  final double txRateBps;
}

class CoreStatusPoller {
  CoreStatusPoller({CoreCliExecutor? cliExecutor})
    : _cliExecutor = cliExecutor ?? _defaultExecutor;

  final CoreCliExecutor _cliExecutor;

  int? _lastRxBytes;
  int? _lastTxBytes;
  DateTime? _lastSampleTime;

  static Future<ProcessResult> _defaultExecutor(
    String executable,
    List<String> arguments,
  ) {
    return Process.run(executable, arguments, runInShell: false);
  }

  void resetSpeedTracking() {
    _lastRxBytes = null;
    _lastTxBytes = null;
    _lastSampleTime = null;
  }

  Future<CorePollResult> poll({
    required String cliPath,
    required int rpcPortalPort,
    String? instanceName,
  }) async {
    final instance = instanceName?.trim() ?? '';
    final baseArgs = <String>[
      '-p',
      '127.0.0.1:$rpcPortalPort',
      '-o',
      'json',
      if (instance.isNotEmpty) ...<String>['--instance-name', instance],
    ];

    final peerArgs = <String>[
      '-p',
      '127.0.0.1:$rpcPortalPort',
      '-v',
      '-o',
      'json',
      if (instance.isNotEmpty) ...<String>['--instance-name', instance],
      'peer',
    ];

    final peerResult = await _cliExecutor(cliPath, peerArgs)
        .timeout(const Duration(seconds: 6));
    if (peerResult.exitCode != 0) {
      final err = peerResult.stderr?.toString().trim() ?? '';
      throw StateError(
        err.isEmpty ? 'easytier-cli peer 返回错误 (${peerResult.exitCode})' : err,
      );
    }

    final parsedPeers = parsePeerListJson(peerResult.stdout?.toString() ?? '');

    PeerInfo? localNode;
    try {
      final nodeResult = await _cliExecutor(
        cliPath,
        <String>[...baseArgs, 'node', 'info'],
      ).timeout(const Duration(seconds: 6));
      if (nodeResult.exitCode == 0) {
        localNode = parseNodeInfoJson(nodeResult.stdout?.toString() ?? '');
      }
    } catch (_) {
      // node info is supplemental; keep peer list data.
    }

    final mergedPeers = <PeerInfo>[];
    final hasLocalInPeers = parsedPeers.any((p) => p.isLocal);
    if (localNode != null && !hasLocalInPeers) {
      mergedPeers.add(localNode);
    }
    for (final peer in parsedPeers) {
      if (peer.isLocal && localNode != null) {
        mergedPeers.add(
          PeerInfo(
            ipv4: peer.ipv4.isNotEmpty ? peer.ipv4 : localNode.ipv4,
            cidr: peer.cidr.isNotEmpty ? peer.cidr : localNode.cidr,
            hostname: peer.hostname.isNotEmpty
                ? peer.hostname
                : localNode.hostname,
            cost: 'Local',
            latencyMs: peer.latencyMs,
            lossRate: peer.lossRate,
            rxBytes: peer.rxBytes,
            txBytes: peer.txBytes,
            tunnelProto: peer.tunnelProto,
            natType: peer.natType.isNotEmpty
                ? peer.natType
                : localNode.natType,
            version: peer.version.isNotEmpty
                ? peer.version
                : localNode.version,
            isLocal: true,
          ),
        );
      } else {
        mergedPeers.add(peer);
      }
    }

    final resolvedLocal = mergedPeers
        .where((p) => p.isLocal)
        .cast<PeerInfo?>()
        .firstWhere((_) => true, orElse: () => localNode);

    var totalRx = 0;
    var totalTx = 0;
    for (final peer in mergedPeers) {
      if (!peer.isLocal) {
        totalRx += peer.rxBytes;
        totalTx += peer.txBytes;
      }
    }

    final now = DateTime.now();
    var rxRate = 0.0;
    var txRate = 0.0;
    if (_lastSampleTime != null && _lastRxBytes != null && _lastTxBytes != null) {
      final elapsedMs = now.difference(_lastSampleTime!).inMilliseconds;
      if (elapsedMs > 0) {
        final dt = elapsedMs / 1000.0;
        final rxDelta = totalRx - _lastRxBytes!;
        final txDelta = totalTx - _lastTxBytes!;
        if (rxDelta >= 0) rxRate = rxDelta / dt;
        if (txDelta >= 0) txRate = txDelta / dt;
      }
    }
    _lastSampleTime = now;
    _lastRxBytes = totalRx;
    _lastTxBytes = totalTx;

    return CorePollResult(
      peers: mergedPeers,
      virtualIpv4: resolvedLocal?.ipv4 ?? '',
      hostname: resolvedLocal?.hostname ?? '',
      rxBytes: totalRx,
      txBytes: totalTx,
      rxRateBps: rxRate,
      txRateBps: txRate,
    );
  }

  static List<PeerInfo> parsePeerListJson(String output) {
    final trimmed = output.trim();
    if (trimmed.isEmpty) {
      return const <PeerInfo>[];
    }
    final decoded = jsonDecode(trimmed);
    final rawItems = _extractPeerItems(decoded);
    final peers = <PeerInfo>[];
    for (final item in rawItems) {
      if (item is! Map) continue;
      final map = _stringMap(item);
      final parsed = _peerFromMap(map);
      if (parsed != null) {
        peers.add(parsed);
      }
    }
    return peers;
  }

  static PeerInfo? parseNodeInfoJson(String output) {
    final trimmed = output.trim();
    if (trimmed.isEmpty) return null;
    final decoded = jsonDecode(trimmed);
    final nodeMap = _extractNodeMap(decoded);
    if (nodeMap == null) return null;

    final cidr = _readCidr(
      nodeMap['virtual_ipv4'] ??
          nodeMap['virtualIpv4'] ??
          nodeMap['ipv4_addr'] ??
          nodeMap['ipv4Addr'] ??
          nodeMap['ipv4'] ??
          nodeMap['cidr'] ??
          nodeMap['address'],
    );
    final ipv4 = _stripCidr(cidr);
    final hostname = _firstString(<Object?>[
      nodeMap['hostname'],
      nodeMap['hostName'],
      nodeMap['name'],
    ]);
    final stun = _asMap(nodeMap['stun_info'] ?? nodeMap['stunInfo']);
    final natType = _firstString(<Object?>[
      stun?['udp_nat_type'],
      stun?['udpNatType'],
      stun?['nat_type'],
      stun?['natType'],
      nodeMap['nat_type'],
    ]);
    final version = _firstString(<Object?>[nodeMap['version']]);

    if (ipv4.isEmpty && hostname.isEmpty) return null;

    return PeerInfo(
      ipv4: ipv4,
      cidr: cidr,
      hostname: hostname,
      cost: 'Local',
      natType: natType,
      version: version,
      isLocal: true,
    );
  }

  static PeerInfo? _peerFromMap(Map<String, Object?> raw) {
    final route = _asMap(raw['route'] ?? raw['route_info'] ?? raw['routeInfo']);
    if (route != null) {
      final peer = _asMap(raw['peer']);
      final cidr = _readCidr(
        route['ipv4_addr'] ??
            route['ipv4Addr'] ??
            route['ipv4'] ??
            route['address'],
      );
      final ipv4 = _stripCidr(cidr);
      final hostname = _firstString(<Object?>[
        route['hostname'],
        route['hostName'],
        peer?['hostname'],
        peer?['name'],
      ]);
      final cost = _routeCostLabel(route['cost']);
      final isLocal = cost.toLowerCase() == 'local';
      final conn = _firstConnection(peer);
      final stats = _asMap(conn?['stats']);
      final tunnel = _asMap(conn?['tunnel']);

      final latencyMs =
          _parseLatencyMs(
            conn?['lat_ms'] ??
                conn?['latMs'] ??
                conn?['latency_ms'] ??
                stats?['lat_ms'] ??
                stats?['latency_ms'] ??
                route['path_latency_latency_first'] ??
                route['path_latency'],
          ) ??
          _parseLatencyUsToMs(stats?['latency_us'] ?? stats?['latencyUs']);

      final lossRate = _parseLossRate(
        conn?['loss_rate'] ??
            conn?['lossRate'] ??
            stats?['loss_rate'] ??
            stats?['lossRate'],
      );

      final rxBytes =
          _parseByteCount(stats?['rx_bytes'] ?? stats?['rxBytes']) ?? 0;
      final txBytes =
          _parseByteCount(stats?['tx_bytes'] ?? stats?['txBytes']) ?? 0;

      final tunnelProto = _firstString(<Object?>[
        tunnel?['tunnel_type'],
        tunnel?['tunnelType'],
        conn?['tunnel_proto'],
        conn?['tunnelProto'],
      ]);
      final stun = _asMap(route['stun_info'] ?? route['stunInfo']);
      final natType = _firstString(<Object?>[
        stun?['udp_nat_type'],
        stun?['nat_type'],
        route['nat_type'],
      ]);
      final version = _firstString(<Object?>[route['version']]);

      if (ipv4.isEmpty && hostname.isEmpty) return null;
      return PeerInfo(
        ipv4: ipv4,
        cidr: cidr,
        hostname: hostname,
        cost: cost,
        latencyMs: latencyMs,
        lossRate: lossRate,
        rxBytes: rxBytes,
        txBytes: txBytes,
        tunnelProto: tunnelProto,
        natType: natType,
        version: version,
        isLocal: isLocal,
      );
    }

    // Flat table JSON format
    final cidr = _readCidr(raw['cidr'] ?? raw['ipv4']);
    final rawIpv4 = _readCidr(raw['ipv4']);
    final ipv4 = _stripCidr(rawIpv4.isNotEmpty ? rawIpv4 : cidr);
    final hostname = _firstString(<Object?>[
      raw['hostname'],
      raw['hostName'],
      raw['name'],
    ]);
    final cost = _routeCostLabel(raw['cost']);
    final isLocal = cost.toLowerCase() == 'local';

    if (ipv4.isEmpty && hostname.isEmpty) return null;

    return PeerInfo(
      ipv4: ipv4,
      cidr: cidr.isNotEmpty ? cidr : ipv4,
      hostname: hostname,
      cost: cost,
      latencyMs: _parseLatencyMs(
        raw['lat_ms'] ?? raw['latMs'] ?? raw['latency_ms'],
      ),
      lossRate: _parseLossRate(raw['loss_rate'] ?? raw['lossRate']),
      rxBytes: _parseByteCount(raw['rx_bytes'] ?? raw['rxBytes']) ?? 0,
      txBytes: _parseByteCount(raw['tx_bytes'] ?? raw['txBytes']) ?? 0,
      tunnelProto: _firstString(<Object?>[
        raw['tunnel_proto'],
        raw['tunnelProto'],
      ]),
      natType: _firstString(<Object?>[raw['nat_type'], raw['natType']]),
      version: _firstString(<Object?>[raw['version']]),
      isLocal: isLocal,
    );
  }

  static List<dynamic> _extractPeerItems(Object? decoded) {
    if (decoded is List<dynamic>) {
      final isMulti =
          decoded.isNotEmpty &&
          decoded.every(
            (e) =>
                e is Map &&
                e.containsKey('result') &&
                (e.containsKey('instance_id') ||
                    e.containsKey('instance_name')),
          );
      if (isMulti) {
        return decoded
            .whereType<Map>()
            .expand((item) {
              final res = item['result'];
              return res is List<dynamic> ? res : const <dynamic>[];
            })
            .toList(growable: false);
      }
      return decoded;
    }
    if (decoded is Map) {
      final map = _stringMap(decoded);
      for (final key in const <String>['result', 'peers', 'items']) {
        final list = map[key];
        if (list is List<dynamic>) {
          return list;
        }
      }
    }
    return const <dynamic>[];
  }

  static Map<String, Object?>? _extractNodeMap(Object? decoded) {
    if (decoded is List<dynamic>) {
      for (final item in decoded) {
        final map = _asMap(item);
        final res = _asMap(map?['result']);
        if (res != null) return res;
        if (map != null) return map;
      }
      return null;
    }
    final map = _asMap(decoded);
    if (map == null) return null;
    return _asMap(map['result']) ?? _asMap(map['node_info']) ?? map;
  }

  static Map<String, Object?>? _firstConnection(Map<String, Object?>? peer) {
    if (peer == null) return null;
    final conns = peer['conns'] ?? peer['connections'];
    if (conns is List<dynamic>) {
      for (final c in conns) {
        final map = _asMap(c);
        if (map != null) return map;
      }
    }
    return null;
  }

  static String _routeCostLabel(Object? rawCost) {
    final text = rawCost?.toString().trim() ?? '';
    if (text.isEmpty) return '';
    final numeric = int.tryParse(text);
    if (numeric == null) return text;
    return switch (numeric) {
      0 => 'Local',
      1 => 'p2p',
      _ => '$numeric',
    };
  }

  static String _readCidr(Object? value) {
    if (value == null) return '';
    if (value is Map) {
      final map = _stringMap(value);
      final address = map['address'] ?? map['addr'];
      String? ipStr;
      if (address is Map) {
        final addrMap = _stringMap(address);
        final rawNum = addrMap['addr'] ?? addrMap['value'];
        if (rawNum is num) {
          ipStr = _ipv4FromUint32(rawNum.toInt());
        } else {
          ipStr = _firstString(<Object?>[
            addrMap['address'],
            addrMap['ip'],
            addrMap['ipv4'],
          ]);
        }
      } else if (address is num) {
        ipStr = _ipv4FromUint32(address.toInt());
      } else if (address is String && address.trim().isNotEmpty) {
        ipStr = address.trim();
      }

      if (ipStr != null && ipStr.isNotEmpty) {
        if (ipStr.contains('/')) return ipStr;
        final prefix = map['network_length'] ?? map['networkLength'] ?? 32;
        return '$ipStr/$prefix';
      }

      final nested =
          map['ipv4_addr'] ??
          map['ipv4Addr'] ??
          map['virtual_ipv4'] ??
          map['virtualIpv4'];
      if (nested != null) {
        final nestedCidr = _readCidr(nested);
        if (nestedCidr.isNotEmpty) return nestedCidr;
      }

      return _firstString(<Object?>[
        map['cidr'],
        map['ipv4_cidr'],
        map['ipv4'],
        map['ip'],
        map['address'],
      ]);
    }
    return value.toString().trim();
  }

  static String _ipv4FromUint32(int value) {
    final u = value & 0xffffffff;
    return '${(u >> 24) & 0xff}.${(u >> 16) & 0xff}.${(u >> 8) & 0xff}.${u & 0xff}';
  }

  static String _stripCidr(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '';
    return trimmed.split('/').first.split(RegExp(r'\s+')).first.trim();
  }

  static double? _parseLatencyMs(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    final text = value.toString().trim();
    if (text.isEmpty || text == '-') return null;
    final match = RegExp(r'[-+]?\d+(?:\.\d+)?').firstMatch(text);
    if (match == null) return null;
    return double.tryParse(match.group(0)!);
  }

  static double? _parseLatencyUsToMs(Object? value) {
    if (value == null) return null;
    final us = value is num
        ? value.toDouble()
        : double.tryParse(value.toString().trim());
    if (us == null) return null;
    return us / 1000.0;
  }

  static double? _parseLossRate(Object? value) {
    if (value == null) return null;
    if (value is num) {
      final v = value.toDouble();
      return v <= 1.0 && v > 0.0 ? v * 100.0 : v;
    }
    final text = value.toString().trim();
    if (text.isEmpty || text == '-') return null;
    final hasPercent = text.contains('%');
    final match = RegExp(r'[-+]?\d+(?:\.\d+)?').firstMatch(text);
    if (match == null) return null;
    final parsed = double.tryParse(match.group(0)!);
    if (parsed == null) return null;
    if (!hasPercent && parsed > 0 && parsed <= 1.0) {
      return parsed * 100.0;
    }
    return parsed;
  }

  static int? _parseByteCount(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final text = value.toString().trim();
    if (text.isEmpty || text == '-') return null;
    final plain = int.tryParse(text);
    if (plain != null) return plain;

    final match = RegExp(
      r'^(\d+(?:\.\d+)?)\s*([a-zA-Z]+)$',
    ).firstMatch(text);
    if (match == null) return null;
    final number = double.tryParse(match.group(1)!);
    if (number == null) return null;
    final unit = match.group(2)!.toUpperCase();
    final multiplier = switch (unit) {
      'B' => 1.0,
      'KB' || 'KIB' => 1024.0,
      'MB' || 'MIB' => 1024.0 * 1024.0,
      'GB' || 'GIB' => 1024.0 * 1024.0 * 1024.0,
      'TB' || 'TIB' => 1024.0 * 1024.0 * 1024.0 * 1024.0,
      _ => 1.0,
    };
    return (number * multiplier).round();
  }

  static Map<String, Object?> _stringMap(Map<dynamic, dynamic> raw) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }

  static Map<String, Object?>? _asMap(Object? value) {
    if (value is Map) {
      return _stringMap(value);
    }
    return null;
  }

  static String _firstString(Iterable<Object?> values) {
    for (final v in values) {
      final text = v?.toString().trim() ?? '';
      if (text.isNotEmpty && text != '-') {
        return text;
      }
    }
    return '';
  }
}
