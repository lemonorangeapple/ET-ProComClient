import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/pro_models.dart';

class ProAuthException implements Exception {
  const ProAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ProSessionExpiredException extends ProAuthException {
  const ProSessionExpiredException([
    super.message = 'EasyTier Pro 登录状态已过期，请重新登录。',
  ]);
}

enum DeviceAuthPollStatus { completed, pending, slowDown }

class DeviceAuthPollResult {
  const DeviceAuthPollResult._({
    required this.status,
    this.tokenSet,
    this.intervalDelta = 5,
  });

  factory DeviceAuthPollResult.completed(ProTokenSet tokenSet) {
    return DeviceAuthPollResult._(
      status: DeviceAuthPollStatus.completed,
      tokenSet: tokenSet,
    );
  }

  factory DeviceAuthPollResult.pending() {
    return const DeviceAuthPollResult._(status: DeviceAuthPollStatus.pending);
  }

  factory DeviceAuthPollResult.slowDown(int intervalDelta) {
    return DeviceAuthPollResult._(
      status: DeviceAuthPollStatus.slowDown,
      intervalDelta: intervalDelta,
    );
  }

  final DeviceAuthPollStatus status;
  final ProTokenSet? tokenSet;
  final int intervalDelta;
}

class ProBootstrapDefaults {
  const ProBootstrapDefaults({
    required this.version,
    required this.configServer,
  });

  final String version;
  final String configServer;
}

class ProConsoleClient {
  ProConsoleClient({
    http.Client? httpClient,
    this.onTokenRefreshed,
    this.onSessionExpired,
  }) : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;
  Future<void> Function(ProTokenSet tokenSet)? onTokenRefreshed;
  Future<void> Function()? onSessionExpired;

  Future<ProTokenSet>? _refreshInFlight;

  Future<ProDeviceAuthPrompt> startDeviceAuth(String consoleBaseUrl) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _send(
      () => _httpClient.post(
        Uri.parse('$base/api/v1/auth/device'),
        body: const <String, String>{
          'client_id': '',
          'scope': 'openid profile email',
        },
      ),
      operation: 'startDeviceAuth',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProAuthException('获取设备验证码失败：${_extractError(_bodyText(response))}');
    }

    final body = _decodeMap(_bodyText(response));
    final rawUri = _stripCancelToken(body['verification_uri']?.toString() ?? '');
    final rawComplete = body['verification_uri_complete']?.toString() ?? '';
    return ProDeviceAuthPrompt(
      deviceCode: body['device_code']?.toString() ?? '',
      userCode: body['user_code']?.toString() ?? '',
      verificationUri: rawUri,
      verificationUriComplete: rawComplete.trim().isNotEmpty
          ? rawComplete
          : rawUri,
      expiresIn: (body['expires_in'] as num?)?.toInt() ?? 600,
      interval: ((body['interval'] as num?)?.toInt() ?? 5).clamp(2, 600),
    );
  }

  Future<DeviceAuthPollResult> pollDeviceAuthToken(
    String consoleBaseUrl,
    String deviceCode,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _send(
      () => _httpClient.post(
        Uri.parse('$base/api/v1/auth/device/token'),
        body: <String, String>{
          'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
          'device_code': deviceCode,
          'client_id': '',
        },
      ),
      operation: 'pollDeviceAuthToken',
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = _decodeMap(_bodyText(response));
      final tokenSet = ProTokenSet(
        accessToken: body['access_token']?.toString() ?? '',
        idToken: body['id_token']?.toString(),
        refreshToken: body['refresh_token']?.toString(),
        tokenType: body['token_type']?.toString() ?? 'Bearer',
        expiresIn: (body['expires_in'] as num?)?.toInt() ?? 3600,
        obtainedAt: DateTime.now().toUtc(),
      );
      if (tokenSet.accessToken.trim().isEmpty) {
        throw const ProAuthException('控制台登录成功但未返回 access_token');
      }
      return DeviceAuthPollResult.completed(tokenSet);
    }

    final body = _tryDecodeMap(_bodyText(response));
    final error = body?['error']?.toString() ?? '';
    final description =
        body?['error_description']?.toString() ??
        body?['description']?.toString() ??
        _extractError(_bodyText(response));

    switch (error) {
      case 'authorization_pending':
        return DeviceAuthPollResult.pending();
      case 'slow_down':
        return DeviceAuthPollResult.slowDown(
          (body?['interval'] as num?)?.toInt() ?? 5,
        );
      case 'expired_token':
        throw const ProAuthException('登录验证码已过期，请重新发起登录');
      case 'access_denied':
        throw const ProAuthException('用户拒绝了登录授权');
      default:
        throw ProAuthException('设备码轮询失败：$description');
    }
  }

  Future<ProTokenSet> refreshToken(
    String consoleBaseUrl,
    ProTokenSet current,
  ) async {
    final existing = _refreshInFlight;
    if (existing != null) {
      return existing;
    }

    final refresh = current.refreshToken?.trim() ?? '';
    if (refresh.isEmpty) {
      await onSessionExpired?.call();
      throw const ProSessionExpiredException();
    }

    final future = _performRefresh(consoleBaseUrl, current, refresh);
    _refreshInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    }
  }

  Future<ProTokenSet> _performRefresh(
    String consoleBaseUrl,
    ProTokenSet previous,
    String refreshToken,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _send(
      () => _httpClient.post(
        Uri.parse('$base/api/v1/auth/device/refresh'),
        body: <String, String>{'refresh_token': refreshToken},
      ),
      operation: 'refreshToken',
    );

    final body = _tryDecodeMap(_bodyText(response));
    final error = body?['error']?.toString() ?? '';
    if (error == 'invalid_grant') {
      await onSessionExpired?.call();
      throw const ProSessionExpiredException();
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProAuthException('刷新登录状态失败：${_extractError(_bodyText(response))}');
    }

    final accessToken = body?['access_token']?.toString().trim() ?? '';
    if (accessToken.isEmpty) {
      throw const ProAuthException('刷新登录状态时未返回 access_token');
    }
    final rotated = body?['refresh_token']?.toString().trim() ?? '';
    final updated = ProTokenSet(
      accessToken: accessToken,
      idToken: body?['id_token']?.toString() ?? previous.idToken,
      refreshToken: rotated.isEmpty ? previous.refreshToken : rotated,
      tokenType: body?['token_type']?.toString() ?? previous.tokenType,
      expiresIn: (body?['expires_in'] as num?)?.toInt() ?? previous.expiresIn,
      obtainedAt: DateTime.now().toUtc(),
    );
    await onTokenRefreshed?.call(updated);
    return updated;
  }

  Future<ProTokenSet> ensureFreshToken(
    String consoleBaseUrl,
    ProTokenSet current, {
    bool force = false,
  }) async {
    if (!force && !current.isExpired) {
      return current;
    }
    return refreshToken(consoleBaseUrl, current);
  }

  Future<ProUser> fetchCurrentUser(
    String consoleBaseUrl,
    ProTokenSet tokenSet,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'fetchCurrentUser',
      send: (token) => _httpClient.get(
        Uri.parse('$base/api/v1/auth/me'),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '获取用户信息失败');
    }

    final body = _decodeMap(_bodyText(response));
    final userMap =
        (body['user'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final rawTenants = body['tenants'] as List<dynamic>? ?? const <dynamic>[];
    final workspaces = rawTenants
        .whereType<Map>()
        .map((item) => item.map((k, v) => MapEntry(k.toString(), v)))
        .map(
          (item) => ProWorkspace(
            id: item['id']?.toString() ?? '',
            name: item['name']?.toString() ?? '',
            capabilities: (item['capabilities'] as List<dynamic>? ?? const [])
                .whereType<String>()
                .toList(growable: false),
          ),
        )
        .where((w) => w.id.isNotEmpty && w.name.isNotEmpty)
        .toList(growable: false);

    return ProUser(
      id: userMap['id']?.toString() ?? '',
      email: userMap['email']?.toString() ?? '',
      displayName: userMap['display_name']?.toString() ?? '',
      workspaces: workspaces,
    );
  }

  Future<List<ProNetwork>> fetchNetworks(
    String consoleBaseUrl,
    ProTokenSet tokenSet,
    String workspaceId,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'fetchNetworks',
      send: (token) => _httpClient.get(
        Uri.parse('$base/api/v1/tenants/$workspaceId/networks'),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '读取网络列表失败');
    }

    final items = _decodeList(_bodyText(response));
    return items
        .map((item) {
          final id = item['id']?.toString() ?? '';
          final runtimeName = item['network_name']?.toString().trim() ?? '';
          final name = item['name']?.toString() ?? runtimeName;
          if (id.isEmpty || name.isEmpty) return null;
          final rawRegions = item['regions'];
          final regions = rawRegions is List<dynamic>
              ? rawRegions.map((r) => r.toString()).toList(growable: false)
              : const <String>[];
          return ProNetwork(
            id: id,
            name: name,
            runtimeNetworkName: runtimeName,
            ipv4Cidr: item['ipv4_cidr']?.toString() ?? '',
            regions: regions,
            lifecycleState: item['lifecycle_state']?.toString() ?? '',
          );
        })
        .whereType<ProNetwork>()
        .toList(growable: false);
  }

  Future<List<ProManagedDevice>> fetchDevices(
    String consoleBaseUrl,
    ProTokenSet tokenSet,
    String workspaceId,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'fetchDevices',
      send: (token) => _httpClient.get(
        Uri.parse('$base/api/v1/tenants/$workspaceId/devices'),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '读取设备列表失败');
    }

    final items = _decodeList(_bodyText(response));
    return items
        .map((item) {
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty) return null;
          final workspaceAuth = item['workspace_authorization'];
          final authMap = workspaceAuth is Map
              ? workspaceAuth.map((k, v) => MapEntry(k.toString(), v))
              : null;
          return ProManagedDevice(
            id: id,
            machineId: item['machine_id']?.toString() ?? '',
            hostname: item['hostname']?.toString() ?? '',
            displayName: item['display_name']?.toString() ?? '',
            approvalState: item['approval_state']?.toString() ?? '',
            connectivityState: item['connectivity_state']?.toString() ?? '',
            lifecycleState: item['lifecycle_state']?.toString() ?? '',
            desiredState: item['desired_state']?.toString() ?? '',
            workspaceId: item['tenant_id']?.toString() ?? '',
            enrollmentKeyId: item['enrollment_key_id']?.toString(),
            workspaceApprovalState: authMap?['approval_state']?.toString(),
            workspaceAuthorizationPresent:
                authMap == null || authMap['desired_state'] == 'present',
          );
        })
        .whereType<ProManagedDevice>()
        .where((d) => !d.removed)
        .toList(growable: false);
  }

  Future<List<ProNetworkNode>> fetchNetworkNodes(
    String consoleBaseUrl,
    ProTokenSet tokenSet,
    String workspaceId,
    String networkId,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'fetchNetworkNodes',
      send: (token) => _httpClient.get(
        Uri.parse(
          '$base/api/v1/tenants/$workspaceId/networks/$networkId/nodes',
        ),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '读取网络节点列表失败');
    }

    final items = _decodeList(_bodyText(response));
    return items
        .map((item) {
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty) return null;
          final rawDevice = item['device'];
          final device = rawDevice is Map
              ? rawDevice.map((k, v) => MapEntry(k.toString(), v))
              : null;
          return ProNetworkNode(
            id: id,
            deviceId:
                item['device_id']?.toString() ??
                device?['id']?.toString() ??
                '',
            machineId:
                item['machine_id']?.toString() ??
                device?['machine_id']?.toString() ??
                '',
            hostname:
                item['hostname']?.toString() ??
                device?['hostname']?.toString() ??
                '',
            connectivityState:
                item['status']?.toString() ??
                item['connectivity_state']?.toString() ??
                device?['connectivity_state']?.toString() ??
                '',
            ipv4:
                item['ipv4_addr']?.toString() ??
                item['ipv4']?.toString() ??
                item['ip']?.toString(),
            desiredState: item['desired_state']?.toString() ?? '',
            lifecycleState: item['lifecycle_state']?.toString() ?? '',
          );
        })
        .whereType<ProNetworkNode>()
        .toList(growable: false);
  }

  Future<String> attachDeviceToNetwork(
    String consoleBaseUrl,
    ProTokenSet tokenSet, {
    required String workspaceId,
    required String networkId,
    required String deviceId,
  }) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'attachDeviceToNetwork',
      send: (token) => _httpClient.post(
        Uri.parse(
          '$base/api/v1/tenants/$workspaceId/networks/$networkId/nodes',
        ),
        headers: <String, String>{
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(<String, String>{'device_id': deviceId}),
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '加入 Pro 网络失败');
    }

    final body = _decodeMap(_bodyText(response));
    final resource =
        (body['resource'] as Map<String, dynamic>?) ??
        (body['node'] as Map<String, dynamic>?) ??
        body;
    final nodeId = resource['id']?.toString() ?? '';
    if (nodeId.isEmpty) {
      throw const ProAuthException('加入网络后服务端未返回节点 ID');
    }
    return nodeId;
  }

  Future<void> removeNetworkNode(
    String consoleBaseUrl,
    ProTokenSet tokenSet, {
    required String workspaceId,
    required String nodeId,
  }) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'removeNetworkNode',
      send: (token) => _httpClient.post(
        Uri.parse('$base/api/v1/tenants/$workspaceId/nodes/$nodeId/remove'),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _authAwareError(response, '退出原 Pro 网络失败');
    }
  }

  Future<ProBootstrapDefaults> fetchLatestBootstrapDefaults(
    String consoleBaseUrl,
  ) async {
    final base = _normalizeBase(consoleBaseUrl);
    final response = await _send(
      () => _httpClient.get(Uri.parse('$base/api/v1/releases/latest')),
      operation: 'fetchLatestBootstrapDefaults',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProAuthException('获取控制台版本配置失败：${_extractError(_bodyText(response))}');
    }

    final body = _decodeMap(_bodyText(response));
    final stable = body['stable'];
    final rawVersion =
        (stable is Map ? stable['version'] : null)?.toString() ??
        body['version']?.toString() ??
        '';
    final version = rawVersion.trim().isEmpty
        ? 'v2.6.4'
        : (rawVersion.startsWith('v') ? rawVersion : 'v$rawVersion');

    final configServerRaw =
        body['web_config_server_url']?.toString().trim() ?? '';
    final configServer = configServerRaw.isEmpty
        ? _fallbackConfigServerUrl(base)
        : configServerRaw;

    return ProBootstrapDefaults(version: version, configServer: configServer);
  }

  Future<ProBootstrapConfig> prepareCoreBootstrap(
    String consoleBaseUrl,
    ProTokenSet tokenSet, {
    required String workspaceId,
    String? enrollmentKeyId,
  }) async {
    final base = _normalizeBase(consoleBaseUrl);
    final defaults = await fetchLatestBootstrapDefaults(base);

    final normalizedBoundKey = enrollmentKeyId?.trim() ?? '';
    if (normalizedBoundKey.isNotEmpty) {
      final secretResp = await _authorizedRequest(
        consoleBaseUrl: base,
        initialTokenSet: tokenSet,
        operation: 'prepareCoreBootstrap.boundSecret',
        send: (token) => _httpClient.get(
          Uri.parse(
            '$base/api/v1/tenants/$workspaceId/device-enrollment-keys/$normalizedBoundKey/secret',
          ),
          headers: <String, String>{'Authorization': 'Bearer $token'},
        ),
      );
      if (secretResp.statusCode >= 200 && secretResp.statusCode < 300) {
        final token =
            _decodeMap(_bodyText(secretResp))['bootstrap_token']?.toString() ??
            '';
        if (token.isNotEmpty) {
          return ProBootstrapConfig(
            bootstrapToken: token,
            version: defaults.version,
            configServer: defaults.configServer,
            enrollmentKeyId: normalizedBoundKey,
          );
        }
      }
    }

    // Look for an existing reusable "Desktop Auto Key"
    final keysResp = await _authorizedRequest(
      consoleBaseUrl: base,
      initialTokenSet: tokenSet,
      operation: 'prepareCoreBootstrap.keys',
      send: (token) => _httpClient.get(
        Uri.parse('$base/api/v1/tenants/$workspaceId/device-enrollment-keys'),
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ),
    );
    if (keysResp.statusCode < 200 || keysResp.statusCode >= 300) {
      throw _authAwareError(keysResp, '读取设备注册密钥列表失败');
    }

    final keyItems = _decodeList(_bodyText(keysResp));
    String? selectedKeyId;
    var bootstrapToken = '';

    for (final item in keyItems) {
      final lifecycleState = item['lifecycle_state']?.toString().toLowerCase();
      final reusable =
          item['id']?.toString().isNotEmpty == true &&
          item['reusable'] != false &&
          item['revoked'] != true &&
          lifecycleState != 'expired' &&
          lifecycleState != 'revoked';
      if (!reusable) continue;

      final displayName =
          (item['display_name'] ?? item['name'])?.toString().trim() ?? '';
      if (displayName == 'Desktop Auto Key') {
        final keyId = item['id']!.toString();
        final secretResp = await _authorizedRequest(
          consoleBaseUrl: base,
          initialTokenSet: tokenSet,
          operation: 'prepareCoreBootstrap.keySecret',
          send: (token) => _httpClient.get(
            Uri.parse(
              '$base/api/v1/tenants/$workspaceId/device-enrollment-keys/$keyId/secret',
            ),
            headers: <String, String>{'Authorization': 'Bearer $token'},
          ),
        );
        if (secretResp.statusCode >= 200 && secretResp.statusCode < 300) {
          final token =
              _decodeMap(
                _bodyText(secretResp),
              )['bootstrap_token']?.toString() ??
              '';
          if (token.isNotEmpty) {
            selectedKeyId = keyId;
            bootstrapToken = token;
            break;
          }
        }
      }
    }

    if (bootstrapToken.isEmpty) {
      final createResp = await _authorizedRequest(
        consoleBaseUrl: base,
        initialTokenSet: tokenSet,
        operation: 'prepareCoreBootstrap.createKey',
        send: (token) => _httpClient.post(
          Uri.parse('$base/api/v1/tenants/$workspaceId/device-enrollment-keys'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(const <String, dynamic>{
            'display_name': 'Desktop Auto Key',
            'reusable': true,
            'pre_approved': true,
          }),
        ),
      );
      if (createResp.statusCode < 200 || createResp.statusCode >= 300) {
        throw _authAwareError(createResp, '创建自动注册密钥失败');
      }
      final body = _decodeMap(_bodyText(createResp));
      bootstrapToken = body['bootstrap_token']?.toString() ?? '';
      selectedKeyId =
          (body['enrollment_key'] as Map<String, dynamic>?)?['id']?.toString();
      if (bootstrapToken.isEmpty) {
        throw const ProAuthException('创建注册密钥后未返回 bootstrap_token');
      }
    }

    return ProBootstrapConfig(
      bootstrapToken: bootstrapToken,
      version: defaults.version,
      configServer: defaults.configServer,
      enrollmentKeyId: selectedKeyId,
    );
  }

  Future<http.Response> _authorizedRequest({
    required String consoleBaseUrl,
    required ProTokenSet initialTokenSet,
    required String operation,
    required Future<http.Response> Function(String accessToken) send,
  }) async {
    final activeTokenSet = await ensureFreshToken(
      consoleBaseUrl,
      initialTokenSet,
    );
    var response = await _send(
      () => send(activeTokenSet.accessToken),
      operation: operation,
    );
    if (response.statusCode == 401) {
      final refreshed = await refreshToken(consoleBaseUrl, activeTokenSet);
      response = await _send(
        () => send(refreshed.accessToken),
        operation: '$operation.retry',
      );
    }
    return response;
  }

  Future<http.Response> _send(
    Future<http.Response> Function() execute, {
    required String operation,
  }) async {
    try {
      return await execute().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ProAuthException('控制台请求超时（$operation），请检查网络连接');
    } on ProAuthException {
      rethrow;
    } catch (error) {
      throw ProAuthException('控制台请求失败（$operation）：$error');
    }
  }

  static String _normalizeBase(String raw) {
    final trimmed = raw.trim().replaceFirst(RegExp(r'/+$'), '');
    return trimmed.isEmpty ? ProConfig.defaultConsoleBaseUrl : trimmed;
  }

  static String _fallbackConfigServerUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    final host = uri?.host.trim() ?? '';
    if (host.isEmpty || host.endsWith('console.easytier.net')) {
      return ProConfig.defaultConfigServerUrl;
    }
    return 'tcp://$host:22020';
  }

  static String _stripCancelToken(String url) {
    return url.split('?cancelToken=').first;
  }

  static String _bodyText(http.Response response) {
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  static Map<String, dynamic> _decodeMap(String source) {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry(k.toString(), v));
    }
    throw const ProAuthException('控制台返回了无法识别的 JSON 格式');
  }

  static Map<String, dynamic>? _tryDecodeMap(String source) {
    try {
      return _decodeMap(source);
    } catch (_) {
      return null;
    }
  }

  static List<Map<String, dynamic>> _decodeList(String source) {
    final decoded = jsonDecode(source);
    if (decoded is List<dynamic>) {
      return decoded
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList(growable: false);
    }
    if (decoded is Map) {
      final map = decoded.map((k, v) => MapEntry(k.toString(), v));
      for (final key in const <String>['items', 'networks', 'nodes', 'devices']) {
        final nested = map[key];
        if (nested is List<dynamic>) {
          return nested
              .whereType<Map>()
              .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
              .toList(growable: false);
        }
      }
    }
    return const <Map<String, dynamic>>[];
  }

  static String _extractError(String source) {
    final map = _tryDecodeMap(source);
    return map?['message']?.toString() ??
        map?['error_description']?.toString() ??
        map?['description']?.toString() ??
        source;
  }

  static ProAuthException _authAwareError(
    http.Response response,
    String prefix,
  ) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      return const ProSessionExpiredException();
    }
    return ProAuthException('$prefix：${_extractError(_bodyText(response))}');
  }

  void dispose() {
    _httpClient.close();
  }
}
