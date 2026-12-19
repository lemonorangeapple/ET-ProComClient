import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/terracotta_models.dart';
import 'core_status_poller.dart';

class ScaffoldingPacketResponse {
  const ScaffoldingPacketResponse({required this.status, required this.data});

  final int status;
  final Uint8List data;

  bool get isOk => status == 0;
}

class ScaffoldingCodec {
  const ScaffoldingCodec._();

  static const String protocolList =
      'c:ping\x00c:protocols\x00c:server_port\x00c:player_ping\x00c:player_profiles_list';

  static final Uint8List pingFingerprint = Uint8List.fromList(<int>[
    0x41,
    0x57,
    0x48,
    0x44,
    0x86,
    0x37,
    0x40,
    0x59,
    0x57,
    0x44,
    0x92,
    0x43,
    0x96,
    0x99,
    0x85,
    0x01,
  ]);

  static Uint8List encodeRequest(String kind, Uint8List body) {
    final kindBytes = ascii.encode(kind);
    if (kindBytes.length > 255) {
      throw ArgumentError.value(kind, 'kind', 'Scaffolding 请求类型长度不能超过 255 字节');
    }
    final out = Uint8List(1 + kindBytes.length + 4 + body.length);
    final bd = ByteData.sublistView(out);
    out[0] = kindBytes.length;
    out.setRange(1, 1 + kindBytes.length, kindBytes);
    bd.setUint32(1 + kindBytes.length, body.length, Endian.big);
    out.setRange(5 + kindBytes.length, out.length, body);
    return out;
  }

  static Uint8List encodeResponse(int status, Uint8List body) {
    final out = Uint8List(5 + body.length);
    final bd = ByteData.sublistView(out);
    out[0] = status & 0xFF;
    bd.setUint32(1, body.length, Endian.big);
    out.setRange(5, out.length, body);
    return out;
  }
}

class _BufferedByteReader {
  List<int> _buffer = <int>[];
  int _offset = 0;

  int get available => _buffer.length - _offset;

  void add(List<int> chunk) {
    if (chunk.isEmpty) return;
    if (_offset > 0 && _offset >= _buffer.length) {
      _buffer = <int>[];
      _offset = 0;
    } else if (_offset > 4096) {
      _buffer = _buffer.sublist(_offset);
      _offset = 0;
    }
    _buffer.addAll(chunk);
  }

  Uint8List? tryPeek(int count) {
    if (available < count) return null;
    return Uint8List.fromList(_buffer.sublist(_offset, _offset + count));
  }

  Uint8List? tryRead(int count) {
    if (available < count) return null;
    final slice = Uint8List.fromList(_buffer.sublist(_offset, _offset + count));
    _offset += count;
    if (_offset == _buffer.length) {
      _buffer = <int>[];
      _offset = 0;
    }
    return slice;
  }
}

class _GuestRecord {
  _GuestRecord({required this.profile, required this.lastSeen});

  TerracottaPlayerProfile profile;
  DateTime lastSeen;
}

class TerracottaScaffoldingServer {
  TerracottaScaffoldingServer({
    required this.mcPort,
    required this.hostProfile,
    this.onProfilesChanged,
    this.onLog,
    this.guestTimeout = const Duration(seconds: 12),
    this.cleanupInterval = const Duration(seconds: 5),
  });

  final int mcPort;
  final TerracottaPlayerProfile hostProfile;
  final void Function(List<TerracottaPlayerProfile> profiles)?
  onProfilesChanged;
  final void Function(String message)? onLog;
  final Duration guestTimeout;
  final Duration cleanupInterval;

  ServerSocket? _server;
  Timer? _cleanupTimer;
  final Set<Socket> _clients = <Socket>{};
  final Map<String, _GuestRecord> _guests = <String, _GuestRecord>{};
  bool _stopped = false;

  int? get port => _server?.port;

  List<TerracottaPlayerProfile> get currentProfiles =>
      List<TerracottaPlayerProfile>.unmodifiable(<TerracottaPlayerProfile>[
        hostProfile,
        ..._guests.values.map((r) => r.profile),
      ]);

  Future<int> start({int bindPort = 0}) async {
    if (_server != null) return _server!.port;
    _stopped = false;
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, bindPort);
    _server = server;

    server.listen(
      _handleClient,
      onError: (Object error) {
        onLog?.call('Scaffolding 服务器异常：$error');
      },
      onDone: () {},
    );

    _cleanupTimer = Timer.periodic(cleanupInterval, (_) => _evictStaleGuests());
    onLog?.call('Scaffolding 服务已监听端口 ${server.port}');
    return server.port;
  }

  void _evictStaleGuests() {
    if (_stopped || _guests.isEmpty) return;
    final now = DateTime.now();
    final expired = <String>[];
    _guests.forEach((machineId, record) {
      if (now.difference(record.lastSeen) >= guestTimeout) {
        expired.add(machineId);
      }
    });
    if (expired.isNotEmpty) {
      for (final id in expired) {
        final removed = _guests.remove(id);
        if (removed != null) {
          onLog?.call('房客 ${removed.profile.name} 心跳超时，已移出列表');
        }
      }
      onProfilesChanged?.call(currentProfiles);
    }
  }

  void _handleClient(Socket socket) {
    if (_stopped) {
      socket.destroy();
      return;
    }
    _clients.add(socket);
    final reader = _BufferedByteReader();

    Future<void> drain() async {
      while (!_stopped) {
        final header = reader.tryPeek(1);
        if (header == null) return;
        final kindLen = header[0];
        final frameHeaderLen = 1 + kindLen + 4;
        final prefix = reader.tryPeek(frameHeaderLen);
        if (prefix == null) return;

        final bd = ByteData.sublistView(prefix);
        final bodyLen = bd.getUint32(1 + kindLen, Endian.big);
        if (bodyLen > 1024 * 1024) {
          socket.destroy();
          return;
        }
        final fullLen = frameHeaderLen + bodyLen;
        final frame = reader.tryRead(fullLen);
        if (frame == null) return;

        final kind = utf8.decode(
          frame.sublist(1, 1 + kindLen),
          allowMalformed: true,
        );
        final body = Uint8List.fromList(frame.sublist(frameHeaderLen, fullLen));

        final resp = _dispatch(kind, body);
        try {
          socket.add(ScaffoldingCodec.encodeResponse(resp.status, resp.data));
          await socket.flush();
        } catch (_) {
          socket.destroy();
          return;
        }
      }
    }

    var draining = false;
    var pendingDrain = false;

    void scheduleDrain() {
      if (draining) {
        pendingDrain = true;
        return;
      }
      draining = true;
      unawaited(
        () async {
          try {
            do {
              pendingDrain = false;
              await drain();
            } while (pendingDrain && !_stopped);
          } finally {
            draining = false;
          }
        }(),
      );
    }

    socket.listen(
      (chunk) {
        reader.add(chunk);
        scheduleDrain();
      },
      onError: (_) {
        _clients.remove(socket);
        socket.destroy();
      },
      onDone: () {
        _clients.remove(socket);
        socket.destroy();
      },
    );
  }

  ScaffoldingPacketResponse _dispatch(String kind, Uint8List body) {
    switch (kind) {
      case 'c:ping':
        return ScaffoldingPacketResponse(status: 0, data: body);

      case 'c:protocols':
        return ScaffoldingPacketResponse(
          status: 0,
          data: Uint8List.fromList(ascii.encode(ScaffoldingCodec.protocolList)),
        );

      case 'c:server_port':
        if (mcPort <= 0 || mcPort > 65535) {
          return ScaffoldingPacketResponse(status: 32, data: Uint8List(0));
        }
        final out = Uint8List(2);
        ByteData.sublistView(out).setUint16(0, mcPort, Endian.big);
        return ScaffoldingPacketResponse(status: 0, data: out);

      case 'c:player_ping':
        try {
          final decoded = jsonDecode(utf8.decode(body));
          if (decoded is! Map) {
            throw const FormatException('player_ping body is not a JSON object');
          }
          final machineId = decoded['machine_id']?.toString().trim() ?? '';
          final name = decoded['name']?.toString().trim() ?? '';
          final vendor = decoded['vendor']?.toString().trim() ?? '';
          if (machineId.isEmpty || name.isEmpty) {
            throw const FormatException('missing machine_id or name');
          }
          if (machineId == hostProfile.machineId) {
            return ScaffoldingPacketResponse(
              status: 255,
              data: Uint8List.fromList(
                utf8.encode('machine_id conflicts with host.'),
              ),
            );
          }

          final now = DateTime.now();
          final existing = _guests[machineId];
          var changed = false;
          if (existing == null) {
            _guests[machineId] = _GuestRecord(
              profile: TerracottaPlayerProfile(
                machineId: machineId,
                name: name,
                vendor: vendor,
                kind: 'GUEST',
              ),
              lastSeen: now,
            );
            changed = true;
            onLog?.call('房客 $name 已接入房间');
          } else {
            existing.lastSeen = now;
            if (existing.profile.name != name ||
                existing.profile.vendor != vendor) {
              existing.profile = TerracottaPlayerProfile(
                machineId: machineId,
                name: name,
                vendor: vendor,
                kind: 'GUEST',
              );
              changed = true;
            }
          }
          if (changed) {
            onProfilesChanged?.call(currentProfiles);
          }
          return ScaffoldingPacketResponse(status: 0, data: Uint8List(0));
        } catch (error) {
          return ScaffoldingPacketResponse(
            status: 255,
            data: Uint8List.fromList(utf8.encode('Invalid player_ping: $error')),
          );
        }

      case 'c:player_profiles_list':
        final payload = currentProfiles.map((p) => p.toJson()).toList();
        return ScaffoldingPacketResponse(
          status: 0,
          data: Uint8List.fromList(utf8.encode(jsonEncode(payload))),
        );

      default:
        return ScaffoldingPacketResponse(
          status: 255,
          data: Uint8List.fromList(
            utf8.encode("Requested protocol hasn't been implemented."),
          ),
        );
    }
  }

  Future<void> stop() async {
    _stopped = true;
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    for (final client in _clients.toList(growable: false)) {
      client.destroy();
    }
    _clients.clear();
    _guests.clear();
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close();
    }
  }
}

class _PendingRequest {
  _PendingRequest(this.completer);

  final Completer<ScaffoldingPacketResponse> completer;
}

class TerracottaScaffoldingClient {
  TerracottaScaffoldingClient._(this._socket) {
    _subscription = _socket.listen(
      _onChunk,
      onError: _onStreamError,
      onDone: _onStreamDone,
    );
  }

  final Socket _socket;
  final _BufferedByteReader _reader = _BufferedByteReader();
  final Queue<_PendingRequest> _pending = Queue<_PendingRequest>();
  StreamSubscription<Uint8List>? _subscription;
  bool _closed = false;

  bool get isClosed => _closed;

  static Future<TerracottaScaffoldingClient> connect(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final socket = await Socket.connect(host, port, timeout: timeout);
    return TerracottaScaffoldingClient._(socket);
  }

  void _onChunk(Uint8List chunk) {
    _reader.add(chunk);
    while (_pending.isNotEmpty) {
      final header = _reader.tryPeek(5);
      if (header == null) return;
      final status = header[0];
      final bodyLen = ByteData.sublistView(header).getUint32(1, Endian.big);
      if (bodyLen > 1024 * 1024) {
        _failAll(StateError('Scaffolding 响应体过大：$bodyLen'));
        unawaited(close());
        return;
      }
      final frame = _reader.tryRead(5 + bodyLen);
      if (frame == null) return;
      final data = Uint8List.fromList(frame.sublist(5));
      final req = _pending.removeFirst();
      if (!req.completer.isCompleted) {
        req.completer.complete(
          ScaffoldingPacketResponse(status: status, data: data),
        );
      }
    }
  }

  void _onStreamError(Object error) {
    _failAll(error);
    _closed = true;
  }

  void _onStreamDone() {
    _failAll(StateError('Scaffolding 连接已关闭'));
    _closed = true;
  }

  void _failAll(Object error) {
    while (_pending.isNotEmpty) {
      final req = _pending.removeFirst();
      if (!req.completer.isCompleted) {
        req.completer.completeError(error);
      }
    }
  }

  Future<ScaffoldingPacketResponse> sendRequest(
    String kind, {
    Uint8List? body,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (_closed) {
      throw StateError('Scaffolding 客户端已关闭');
    }
    final completer = Completer<ScaffoldingPacketResponse>();
    final pending = _PendingRequest(completer);
    _pending.add(pending);

    try {
      final encoded = ScaffoldingCodec.encodeRequest(
        kind,
        body ?? Uint8List(0),
      );
      _socket.add(encoded);
      await _socket.flush();
    } catch (error) {
      _pending.remove(pending);
      if (!completer.isCompleted) completer.completeError(error);
    }

    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pending.remove(pending);
        throw TimeoutException('Scaffolding 请求超时：$kind');
      },
    );
  }

  Future<bool> ping({Uint8List? payload}) async {
    final probe = payload ?? ScaffoldingCodec.pingFingerprint;
    final resp = await sendRequest('c:ping', body: probe);
    if (!resp.isOk || resp.data.length != probe.length) return false;
    for (var i = 0; i < probe.length; i++) {
      if (resp.data[i] != probe[i]) return false;
    }
    return true;
  }

  Future<List<String>> fetchProtocols({List<String>? offered}) async {
    final offeredBody = offered == null || offered.isEmpty
        ? ScaffoldingCodec.protocolList
        : offered.join('\x00');
    final resp = await sendRequest(
      'c:protocols',
      body: Uint8List.fromList(ascii.encode(offeredBody)),
    );
    if (!resp.isOk) {
      throw StateError('c:protocols 失败（状态码 ${resp.status}）');
    }
    final text = ascii.decode(resp.data, allowInvalid: true);
    return text.split('\x00').where((e) => e.isNotEmpty).toList(growable: false);
  }

  Future<int> fetchServerPort() async {
    final resp = await sendRequest('c:server_port');
    if (!resp.isOk) {
      if (resp.status == 32) {
        throw StateError('房主 Minecraft 服务器尚未启动');
      }
      throw StateError('获取房主游戏端口失败（状态码 ${resp.status}）');
    }
    if (resp.data.length != 2) {
      throw StateError('房主返回的端口数据长度无效：${resp.data.length}');
    }
    return ByteData.sublistView(resp.data).getUint16(0, Endian.big);
  }

  Future<void> sendPlayerPing(TerracottaPlayerProfile localProfile) async {
    final body = Uint8List.fromList(
      utf8.encode(
        jsonEncode(<String, String>{
          'machine_id': localProfile.machineId,
          'name': localProfile.name,
          'vendor': localProfile.vendor,
        }),
      ),
    );
    final resp = await sendRequest('c:player_ping', body: body);
    if (!resp.isOk) {
      throw StateError('c:player_ping 失败（状态码 ${resp.status}）');
    }
  }

  Future<List<TerracottaPlayerProfile>> fetchPlayerProfiles({
    required String localMachineId,
  }) async {
    final resp = await sendRequest('c:player_profiles_list');
    if (!resp.isOk) {
      throw StateError('c:player_profiles_list 失败（状态码 ${resp.status}）');
    }
    final decoded = jsonDecode(utf8.decode(resp.data));
    if (decoded is! List<dynamic>) {
      throw StateError('玩家列表格式无效');
    }
    final profiles = <TerracottaPlayerProfile>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final map = item.map((k, v) => MapEntry(k.toString(), v));
      final profile = TerracottaPlayerProfile.fromJson(map);
      if (profile.machineId == localMachineId) {
        profiles.add(
          TerracottaPlayerProfile(
            machineId: profile.machineId,
            name: profile.name,
            vendor: profile.vendor,
            kind: 'LOCAL',
          ),
        );
      } else {
        profiles.add(profile);
      }
    }
    return profiles;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _failAll(StateError('Scaffolding 客户端已关闭'));
    await _subscription?.cancel();
    _subscription = null;
    _socket.destroy();
  }
}

class TerracottaPortForwarder {
  TerracottaPortForwarder({CoreCliExecutor? cliExecutor})
    : _cliExecutor = cliExecutor ?? _defaultExecutor;

  final CoreCliExecutor _cliExecutor;

  static Future<ProcessResult> _defaultExecutor(
    String executable,
    List<String> arguments,
  ) {
    return Process.run(executable, arguments, runInShell: false);
  }

  Future<int> allocateLocalPort({int? preferredPort}) async {
    if (preferredPort != null && preferredPort > 0 && preferredPort <= 65535) {
      try {
        final server = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          preferredPort,
        );
        final port = server.port;
        await server.close();
        return port;
      } catch (_) {
        // Preferred shadow port is occupied; fall through to ephemeral port.
      }
    }
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close();
    return port;
  }

  Future<void> addForward({
    required String cliPath,
    required int rpcPortalPort,
    required String protocol,
    required int localPort,
    required String remoteHost,
    required int remotePort,
    int maxAttempts = 3,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final result = await _cliExecutor(
          cliPath,
          <String>[
            '-p',
            '127.0.0.1:$rpcPortalPort',
            'port-forward',
            'add',
            protocol,
            '0.0.0.0:$localPort',
            '$remoteHost:$remotePort',
          ],
        ).timeout(const Duration(seconds: 6));
        if (result.exitCode == 0) return;
        final stderr = result.stderr?.toString().trim() ?? '';
        final stdout = result.stdout?.toString().trim() ?? '';
        lastError = stderr.isNotEmpty
            ? stderr
            : (stdout.isNotEmpty ? stdout : '退出码 ${result.exitCode}');
      } catch (error) {
        lastError = error;
      }
      if (attempt + 1 < maxAttempts) {
        await Future<void>.delayed(Duration(milliseconds: attempt * 600 + 300));
      }
    }
    throw StateError(
      '创建端口转发失败 ($protocol $localPort -> $remoteHost:$remotePort)：$lastError',
    );
  }
}

class MinecraftLanService {
  const MinecraftLanService();

  static const String multicastIpv4 = '224.0.2.60';
  static const int multicastPort = 4445;
  static const String broadcastMotdPrefix = '陶瓦联机 · ';

  Future<List<DiscoveredLanWorld>> scanLanWorlds({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        multicastPort,
        reuseAddress: true,
      );
      socket.joinMulticast(InternetAddress(multicastIpv4));
    } catch (_) {
      socket?.close();
      return const <DiscoveredLanWorld>[];
    }

    final found = <int, String>{};
    final done = Completer<void>();
    final timer = Timer(timeout, () {
      if (!done.isCompleted) done.complete();
    });

    final sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket?.receive();
      if (datagram == null) return;
      final text = utf8.decode(datagram.data, allowMalformed: true);
      final parsed = parseLanAnnouncement(text);
      if (parsed != null && !parsed.motd.startsWith(broadcastMotdPrefix)) {
        found[parsed.port] = parsed.motd;
      }
    });

    await done.future;
    timer.cancel();
    await sub.cancel();
    socket.close();

    return found.entries
        .map((e) => DiscoveredLanWorld(port: e.key, motd: e.value))
        .toList(growable: false);
  }

  static DiscoveredLanWorld? parseLanAnnouncement(String payload) {
    final motdStart = payload.indexOf('[MOTD]');
    final motdEnd = payload.indexOf('[/MOTD]');
    final adStart = payload.indexOf('[AD]');
    final adEnd = payload.indexOf('[/AD]');
    if (motdStart < 0 || motdEnd <= motdStart || adStart < 0 || adEnd <= adStart) {
      return null;
    }
    final motd = payload.substring(motdStart + 6, motdEnd).trim();
    final portText = payload.substring(adStart + 4, adEnd).trim();
    final port = int.tryParse(portText);
    if (port == null || port <= 0 || port > 65535) return null;
    return DiscoveredLanWorld(port: port, motd: motd);
  }
}

class TerracottaLanBroadcaster {
  TerracottaLanBroadcaster({required this.localPort, required this.roomCode});

  final int localPort;
  final String roomCode;

  RawDatagramSocket? _socket;
  Timer? _timer;

  Future<void> start() async {
    if (_socket != null) return;
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      socket.multicastHops = 4;
      socket.multicastLoopback = true;
      _socket = socket;

      final target = InternetAddress(MinecraftLanService.multicastIpv4);
      final message = utf8.encode(
        '[MOTD]${MinecraftLanService.broadcastMotdPrefix}$roomCode[/MOTD][AD]$localPort[/AD]',
      );

      void sendOnce() {
        try {
          _socket?.send(message, target, MinecraftLanService.multicastPort);
        } catch (_) {}
      }

      sendOnce();
      _timer = Timer.periodic(
        const Duration(milliseconds: 1500),
        (_) => sendOnce(),
      );
    } catch (_) {
      stop();
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
  }
}

class TerracottaNodeListService {
  TerracottaNodeListService({
    http.Client? httpClient,
    this._regionOverride,
    this.requestTimeout = const Duration(seconds: 4),
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final http.Client _httpClient;
  final bool _ownsClient;
  final String? _regionOverride;
  final Duration requestTimeout;

  List<String>? _cachedDynamicNodes;

  static String detectMachineRegion([String? localeName]) {
    final raw = (localeName ?? Platform.localeName).trim();
    if (raw.isEmpty) return '';
    // Strip encoding suffix (e.g. zh_CN.UTF-8 -> zh_CN)
    final cleaned = raw.split('.').first;
    final parts = cleaned.split(RegExp(r'[-_]'));
    for (var i = parts.length - 1; i >= 1; i--) {
      final part = parts[i].trim().toUpperCase();
      if (part.length == 2 && RegExp(r'^[A-Z]{2}$').hasMatch(part)) {
        return part;
      }
    }
    return '';
  }

  Future<List<String>> fetchHmclNodes({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedDynamicNodes != null) {
      return _cachedDynamicNodes!;
    }

    final targetRegion = (_regionOverride ?? detectMachineRegion())
        .trim()
        .toUpperCase();

    try {
      final response = await _httpClient
          .get(Uri.parse(TerracottaConfig.hmclNodeListUrl))
          .timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _cachedDynamicNodes = const <String>[];
        return _cachedDynamicNodes!;
      }

      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      final decoded = jsonDecode(body);
      if (decoded is! List<dynamic>) {
        _cachedDynamicNodes = const <String>[];
        return _cachedDynamicNodes!;
      }

      final nodes = <String>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final urlText = item['url']?.toString().trim() ?? '';
        if (urlText.isEmpty) continue;
        final uri = Uri.tryParse(urlText);
        if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
          continue;
        }
        final region = item['region']?.toString().trim().toUpperCase() ?? '';
        if (region.isEmpty ||
            (targetRegion.isNotEmpty && region == targetRegion)) {
          nodes.add(urlText);
        }
      }

      _cachedDynamicNodes = List<String>.unmodifiable(nodes);
      return _cachedDynamicNodes!;
    } catch (_) {
      _cachedDynamicNodes = const <String>[];
      return _cachedDynamicNodes!;
    }
  }

  Future<List<String>> resolveUnifiedPublicNodes({
    bool forceRefresh = false,
  }) async {
    final dynamicNodes = await fetchHmclNodes(forceRefresh: forceRefresh);
    return TerracottaConfig.mergePublicNodes(dynamicNodes);
  }

  void dispose() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }
}
