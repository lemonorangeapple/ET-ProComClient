import 'community_config.dart';

enum ProAuthMethod {
  consoleAccount('console_account', '控制台账号登录'),
  deviceToken('device_token', '设备令牌直连');

  const ProAuthMethod(this.id, this.label);

  final String id;
  final String label;

  static ProAuthMethod fromId(String? value) {
    return switch (value?.trim()) {
      'device_token' => ProAuthMethod.deviceToken,
      _ => ProAuthMethod.consoleAccount,
    };
  }
}

class ProTokenSet {
  const ProTokenSet({
    required this.accessToken,
    required this.expiresIn,
    required this.obtainedAt,
    this.refreshToken,
    this.idToken,
    this.tokenType = 'Bearer',
  });

  final String accessToken;
  final String? refreshToken;
  final String? idToken;
  final String tokenType;
  final int expiresIn;
  final DateTime obtainedAt;

  bool get isExpired {
    final expiry = obtainedAt.add(Duration(seconds: expiresIn));
    return DateTime.now().toUtc().isAfter(
      expiry.subtract(const Duration(seconds: 60)),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'access_token': accessToken,
      'refresh_token': refreshToken,
      'id_token': idToken,
      'token_type': tokenType,
      'expires_in': expiresIn,
      'obtained_at': obtainedAt.toUtc().toIso8601String(),
    };
  }

  factory ProTokenSet.fromJson(Map<String, dynamic> json) {
    return ProTokenSet(
      accessToken: json['access_token']?.toString() ?? '',
      refreshToken: json['refresh_token']?.toString(),
      idToken: json['id_token']?.toString(),
      tokenType: json['token_type']?.toString() ?? 'Bearer',
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 3600,
      obtainedAt:
          DateTime.tryParse(json['obtained_at']?.toString() ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

class ProWorkspace {
  const ProWorkspace({
    required this.id,
    required this.name,
    this.capabilities = const <String>[],
  });

  final String id;
  final String name;
  final List<String> capabilities;
}

class ProUser {
  const ProUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.workspaces,
  });

  final String id;
  final String email;
  final String displayName;
  final List<ProWorkspace> workspaces;

  String get displayLabel {
    final name = displayName.trim();
    if (name.isNotEmpty) return name;
    final mail = email.trim();
    if (mail.isNotEmpty) return mail;
    return id;
  }
}

class ProSession {
  const ProSession({required this.user, required this.tokenSet});

  final ProUser user;
  final ProTokenSet tokenSet;
}

class ProDeviceAuthPrompt {
  const ProDeviceAuthPrompt({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    required this.verificationUriComplete,
    required this.expiresIn,
    required this.interval,
  });

  final String deviceCode;
  final String userCode;
  final String verificationUri;
  final String verificationUriComplete;
  final int expiresIn;
  final int interval;
}

class ProNetwork {
  const ProNetwork({
    required this.id,
    required this.name,
    this.runtimeNetworkName = '',
    this.ipv4Cidr = '',
    this.regions = const <String>[],
    this.lifecycleState = '',
  });

  final String id;
  final String name;
  final String runtimeNetworkName;
  final String ipv4Cidr;
  final List<String> regions;
  final String lifecycleState;

  String get effectiveInstanceName {
    final runtime = runtimeNetworkName.trim();
    return runtime.isNotEmpty ? runtime : name;
  }
}

class ProManagedDevice {
  const ProManagedDevice({
    required this.id,
    required this.machineId,
    required this.hostname,
    required this.approvalState,
    required this.connectivityState,
    this.displayName = '',
    this.lifecycleState = '',
    this.desiredState = '',
    this.workspaceId = '',
    this.enrollmentKeyId,
    this.workspaceApprovalState,
    this.workspaceAuthorizationPresent = true,
  });

  final String id;
  final String machineId;
  final String hostname;
  final String displayName;
  final String approvalState;
  final String connectivityState;
  final String lifecycleState;
  final String desiredState;
  final String workspaceId;
  final String? enrollmentKeyId;
  final String? workspaceApprovalState;
  final bool workspaceAuthorizationPresent;

  bool get approved =>
      approvalState.toLowerCase() == 'approved' &&
      workspaceAuthorizationPresent &&
      (workspaceApprovalState == null ||
          workspaceApprovalState!.toLowerCase() == 'approved');

  bool get online => connectivityState.toLowerCase() == 'online';

  bool get removed {
    return approvalState.toLowerCase() == 'removed' ||
        connectivityState.toLowerCase() == 'removed' ||
        lifecycleState.toLowerCase() == 'deleted' ||
        desiredState.toLowerCase() == 'absent';
  }
}

class ProNetworkNode {
  const ProNetworkNode({
    required this.id,
    required this.deviceId,
    required this.machineId,
    required this.hostname,
    required this.connectivityState,
    this.ipv4,
    this.desiredState = '',
    this.lifecycleState = '',
  });

  final String id;
  final String deviceId;
  final String machineId;
  final String hostname;
  final String connectivityState;
  final String? ipv4;
  final String desiredState;
  final String lifecycleState;

  bool get attached {
    return desiredState.toLowerCase() != 'absent' &&
        lifecycleState.toLowerCase() != 'delete_pending' &&
        lifecycleState.toLowerCase() != 'deleted' &&
        connectivityState.toLowerCase() != 'removed';
  }
}

class ProBootstrapConfig {
  const ProBootstrapConfig({
    required this.bootstrapToken,
    required this.version,
    required this.configServer,
    this.enrollmentKeyId,
  });

  final String bootstrapToken;
  final String version;
  final String configServer;
  final String? enrollmentKeyId;
}

class ProConfig {
  const ProConfig({
    this.consoleBaseUrl = defaultConsoleBaseUrl,
    this.authMethod = ProAuthMethod.consoleAccount,
    this.selectedWorkspaceId = '',
    this.selectedNetworkId = '',
    this.selectedNetworkName = '',
    this.selectedRuntimeNetworkName = '',
    this.enrollmentKeyId = '',
    this.deviceId = '',
    this.manualBootstrapToken = '',
    this.manualConfigServer = defaultConfigServerUrl,
    this.rpcPortalPort = defaultRpcPortalPort,
    this.detachPreviousNetworkOnSwitch = true,
    this.consoleLogLevel = 'info',
    this.extraArgs = '',
  });

  static const String defaultConsoleBaseUrl = 'https://api.console.easytier.net';
  static const String defaultConfigServerUrl =
      'tcp://et-web.console.easytier.net:22020';
  static const int defaultRpcPortalPort = 15889;

  final String consoleBaseUrl;
  final ProAuthMethod authMethod;
  final String selectedWorkspaceId;
  final String selectedNetworkId;
  final String selectedNetworkName;
  final String selectedRuntimeNetworkName;
  final String enrollmentKeyId;
  final String deviceId;
  final String manualBootstrapToken;
  final String manualConfigServer;
  final int rpcPortalPort;
  final bool detachPreviousNetworkOnSwitch;
  final String consoleLogLevel;
  final String extraArgs;

  String get normalizedConsoleBaseUrl {
    final trimmed = consoleBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    return trimmed.isEmpty ? defaultConsoleBaseUrl : trimmed;
  }

  String get normalizedManualConfigServer {
    final trimmed = manualConfigServer.trim().replaceFirst(RegExp(r'/+$'), '');
    return trimmed.isEmpty ? defaultConfigServerUrl : trimmed;
  }

  String get webConsoleUrl {
    final uri = Uri.tryParse(normalizedConsoleBaseUrl);
    if (uri == null || uri.host.isEmpty) {
      return 'https://console.easytier.net/';
    }
    final host = uri.host == 'api.console.easytier.net'
        ? 'console.easytier.net'
        : uri.host;
    return uri.replace(host: host, path: '/', query: null).toString();
  }

  List<String> buildProCoreArguments({
    required String configServer,
    required String bootstrapToken,
    required String machineId,
  }) {
    final serverBase = configServer.trim().replaceFirst(RegExp(r'/+$'), '');
    final token = bootstrapToken.trim().replaceFirst(RegExp(r'^/+'), '');
    final fullConfigServer = token.isEmpty ? serverBase : '$serverBase/$token';
    final level = consoleLogLevel.trim().isEmpty
        ? 'info'
        : consoleLogLevel.trim();

    final args = <String>[
      '--config-server',
      fullConfigServer,
      '--secure-mode=true',
      '--machine-id',
      machineId.trim(),
      '--rpc-portal',
      '127.0.0.1:$rpcPortalPort',
      '--console-log-level',
      level,
    ];

    if (extraArgs.trim().isNotEmpty) {
      args.addAll(CommunityConfig.splitCommandArgs(extraArgs));
    }
    return args;
  }

  ProConfig copyWith({
    String? consoleBaseUrl,
    ProAuthMethod? authMethod,
    String? selectedWorkspaceId,
    String? selectedNetworkId,
    String? selectedNetworkName,
    String? selectedRuntimeNetworkName,
    String? enrollmentKeyId,
    String? deviceId,
    String? manualBootstrapToken,
    String? manualConfigServer,
    int? rpcPortalPort,
    bool? detachPreviousNetworkOnSwitch,
    String? consoleLogLevel,
    String? extraArgs,
  }) {
    return ProConfig(
      consoleBaseUrl: consoleBaseUrl ?? this.consoleBaseUrl,
      authMethod: authMethod ?? this.authMethod,
      selectedWorkspaceId: selectedWorkspaceId ?? this.selectedWorkspaceId,
      selectedNetworkId: selectedNetworkId ?? this.selectedNetworkId,
      selectedNetworkName: selectedNetworkName ?? this.selectedNetworkName,
      selectedRuntimeNetworkName:
          selectedRuntimeNetworkName ?? this.selectedRuntimeNetworkName,
      enrollmentKeyId: enrollmentKeyId ?? this.enrollmentKeyId,
      deviceId: deviceId ?? this.deviceId,
      manualBootstrapToken: manualBootstrapToken ?? this.manualBootstrapToken,
      manualConfigServer: manualConfigServer ?? this.manualConfigServer,
      rpcPortalPort: rpcPortalPort ?? this.rpcPortalPort,
      detachPreviousNetworkOnSwitch:
          detachPreviousNetworkOnSwitch ?? this.detachPreviousNetworkOnSwitch,
      consoleLogLevel: consoleLogLevel ?? this.consoleLogLevel,
      extraArgs: extraArgs ?? this.extraArgs,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'console_base_url': consoleBaseUrl,
      'auth_method': authMethod.id,
      'selected_workspace_id': selectedWorkspaceId,
      'selected_network_id': selectedNetworkId,
      'selected_network_name': selectedNetworkName,
      'selected_runtime_network_name': selectedRuntimeNetworkName,
      'enrollment_key_id': enrollmentKeyId,
      'device_id': deviceId,
      'manual_bootstrap_token': manualBootstrapToken,
      'manual_config_server': manualConfigServer,
      'rpc_portal_port': rpcPortalPort,
      'detach_previous_network_on_switch': detachPreviousNetworkOnSwitch,
      'console_log_level': consoleLogLevel,
      'extra_args': extraArgs,
    };
  }

  factory ProConfig.fromJson(Map<String, dynamic> json) {
    return ProConfig(
      consoleBaseUrl:
          json['console_base_url']?.toString() ?? defaultConsoleBaseUrl,
      authMethod: ProAuthMethod.fromId(json['auth_method']?.toString()),
      selectedWorkspaceId: json['selected_workspace_id']?.toString() ?? '',
      selectedNetworkId: json['selected_network_id']?.toString() ?? '',
      selectedNetworkName: json['selected_network_name']?.toString() ?? '',
      selectedRuntimeNetworkName:
          json['selected_runtime_network_name']?.toString() ?? '',
      enrollmentKeyId: json['enrollment_key_id']?.toString() ?? '',
      deviceId: json['device_id']?.toString() ?? '',
      manualBootstrapToken: json['manual_bootstrap_token']?.toString() ?? '',
      manualConfigServer:
          json['manual_config_server']?.toString() ?? defaultConfigServerUrl,
      rpcPortalPort:
          (json['rpc_portal_port'] as num?)?.toInt() ?? defaultRpcPortalPort,
      detachPreviousNetworkOnSwitch:
          json['detach_previous_network_on_switch'] is bool
          ? json['detach_previous_network_on_switch'] as bool
          : true,
      consoleLogLevel: json['console_log_level']?.toString() ?? 'info',
      extraArgs: json['extra_args']?.toString() ?? '',
    );
  }
}

String redactSecretText(String input) {
  var result = input;
  // Redact token segment in --config-server URLs regardless of scheme
  result = result.replaceAllMapped(
    RegExp(
      r'(--config-server(?:\s+|=)"?(?:[a-zA-Z0-9+.-]+:\/\/)?[^\s/"]+\/)([^\s"/?#]+)',
    ),
    (match) => '${match.group(1)}<redacted>',
  );

  // Redact single-segment tokens on tunnel config-server schemes (tcp/udp/ws/wss)
  result = result.replaceAllMapped(
    RegExp(r'((?:tcp|udp|ws|wss):\/\/[^\s/]+\/)([^\s"/?#]+)'),
    (match) => '${match.group(1)}<redacted>',
  );

  // Redact --network-secret <value> and --network-secret=<value>
  result = result.replaceAllMapped(
    RegExp(r'(--network-secret(?:\s+|=))("[^"]*"|\S+)'),
    (match) => '${match.group(1)}******',
  );

  // Redact Bearer tokens if any appear
  result = result.replaceAllMapped(
    RegExp(r'(Bearer\s+)([^\s"]+)'),
    (match) => '${match.group(1)}<redacted>',
  );

  return result;
}
