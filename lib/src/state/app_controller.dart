import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_mode.dart';
import '../models/app_settings.dart';
import '../models/community_config.dart';
import '../models/pro_models.dart';
import '../models/terracotta_models.dart';
import '../services/core_binary_manager.dart';
import '../services/core_process_runner.dart';
import '../services/core_status_poller.dart';
import '../services/pro_console_client.dart';
import '../services/settings_store.dart';
import '../services/terracotta_scaffolding_service.dart';
import '../services/tray_service.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri url);
typedef TerracottaClientConnector =
    Future<TerracottaScaffoldingClient> Function(String host, int port);

class AppController extends ChangeNotifier {
  AppController({
    required this._settingsStore,
    required this._binaryManager,
    required this._proConsoleClient,
    required this._processRunner,
    required this._statusPoller,
    required this._trayService,
    TerracottaPortForwarder? portForwarder,
    MinecraftLanService? lanService,
    TerracottaNodeListService? terracottaNodeListService,
    TerracottaClientConnector? terracottaClientConnector,
    ExternalUrlLauncher? urlLauncher,
    this.statusPollInterval = const Duration(seconds: 2),
    this.deviceRegistrationPollInterval = const Duration(seconds: 1),
    this.maxDeviceRegistrationAttempts = 20,
    this.terracottaDiscoveryPollInterval = const Duration(seconds: 2),
    this.terracottaMaxDiscoveryAttempts = 15,
    this.terracottaPingRetryInterval = const Duration(seconds: 2),
    this.terracottaMaxPingAttempts = 20,
    this.terracottaHeartbeatInterval = const Duration(seconds: 5),
  }) : _portForwarder = portForwarder ?? TerracottaPortForwarder(),
       _lanService = lanService ?? const MinecraftLanService(),
       _terracottaNodeListService =
           terracottaNodeListService ?? TerracottaNodeListService(),
       _terracottaClientConnector =
           terracottaClientConnector ?? _defaultTerracottaClientConnector,
       _urlLauncher = urlLauncher ?? _defaultLaunchUrl;

  static const int maxLogEntries = 1500;
  static const String _terracottaVendor = 'ET-ProComClient';

  final SettingsStore _settingsStore;
  final CoreBinaryManager _binaryManager;
  final ProConsoleClient _proConsoleClient;
  final CoreProcessRunner _processRunner;
  final CoreStatusPoller _statusPoller;
  final TrayService _trayService;
  final TerracottaPortForwarder _portForwarder;
  final MinecraftLanService _lanService;
  final TerracottaNodeListService _terracottaNodeListService;
  final TerracottaClientConnector _terracottaClientConnector;
  final ExternalUrlLauncher _urlLauncher;

  final Duration statusPollInterval;
  final Duration deviceRegistrationPollInterval;
  final int maxDeviceRegistrationAttempts;
  final Duration terracottaDiscoveryPollInterval;
  final int terracottaMaxDiscoveryAttempts;
  final Duration terracottaPingRetryInterval;
  final int terracottaMaxPingAttempts;
  final Duration terracottaHeartbeatInterval;

  final ListQueue<LogEntry> _logs = ListQueue<LogEntry>();

  AppSettings _settings = const AppSettings();
  CommunityConfig _communityConfig = const CommunityConfig();
  ProConfig _proConfig = const ProConfig();
  TerracottaConfig _terracottaConfig = const TerracottaConfig();
  TerracottaRuntimeState _terracottaState = const TerracottaRuntimeState.idle();
  List<String> _terracottaDynamicNodes = const <String>[];
  bool _isRefreshingTerracottaNodes = false;
  ConnectionSnapshot _snapshot = ConnectionSnapshot.disconnected(
    ClientEdition.community,
  );
  ProSession? _proSession;
  ProDeviceAuthPrompt? _pendingAuthPrompt;
  bool _isAuthenticatingPro = false;
  List<ProNetwork> _proNetworks = const <ProNetwork>[];
  bool _isLoadingProNetworks = false;
  String? _proNoticeMessage;
  CoreDownloadProgress? _downloadProgress;
  ResolvedCoreBinaries? _binaries;
  String? _coreVersion;
  bool _isElevated = true;
  String _machineId = '';
  bool _initialized = false;
  bool _disposed = false;

  Future<void>? _actionQueue;
  int _operationGeneration = 0;
  int _authGeneration = 0;
  Timer? _pollTimer;
  Timer? _authPollTimer;
  Timer? _terracottaHeartbeatTimer;
  Completer<void>? _authPollCompleter;
  bool _pollInFlight = false;
  int? _activeRpcPort;
  String? _activeInstanceName;
  TerracottaScaffoldingServer? _scaffoldingServer;
  TerracottaScaffoldingClient? _scaffoldingClient;
  TerracottaLanBroadcaster? _lanBroadcaster;

  AppSettings get settings => _settings;
  CommunityConfig get communityConfig => _communityConfig;
  ProConfig get proConfig => _proConfig;
  TerracottaConfig get terracottaConfig => _terracottaConfig;
  TerracottaRuntimeState get terracottaState => _terracottaState;
  List<String> get terracottaDynamicNodes => _terracottaDynamicNodes;
  List<String> get terracottaPublicNodes =>
      TerracottaConfig.mergePublicNodes(_terracottaDynamicNodes);
  bool get isRefreshingTerracottaNodes => _isRefreshingTerracottaNodes;
  ConnectionSnapshot get snapshot => _snapshot;
  ProSession? get proSession => _proSession;
  ProDeviceAuthPrompt? get pendingAuthPrompt => _pendingAuthPrompt;
  bool get isAuthenticatingPro => _isAuthenticatingPro;
  List<ProNetwork> get proNetworks => _proNetworks;
  bool get isLoadingProNetworks => _isLoadingProNetworks;
  String? get proNoticeMessage => _proNoticeMessage;
  CoreDownloadProgress? get downloadProgress => _downloadProgress;
  ResolvedCoreBinaries? get binaries => _binaries;
  CorePlatformTarget get platformTarget => _binaryManager.platformTarget;
  String get coreExecutableName => _binaryManager.coreExecutableName;
  String get cliExecutableName => _binaryManager.cliExecutableName;
  String? get coreVersion => _coreVersion;
  bool get isElevated => _isElevated;
  String get machineId => _machineId;
  bool get initialized => _initialized;
  List<LogEntry> get logs => List<LogEntry>.unmodifiable(_logs);

  ProNetwork? get selectedProNetwork {
    final targetId = _proConfig.selectedNetworkId.trim();
    if (targetId.isEmpty) return null;
    for (final net in _proNetworks) {
      if (net.id == targetId) return net;
    }
    return null;
  }

  static Future<bool> _defaultLaunchUrl(Uri url) async {
    return launchUrl(url, mode: LaunchMode.externalApplication);
  }

  static Future<TerracottaScaffoldingClient> _defaultTerracottaClientConnector(
    String host,
    int port,
  ) {
    return TerracottaScaffoldingClient.connect(host, port);
  }

  Future<void> initialize() async {
    _settings = await _settingsStore.loadSettings();
    _communityConfig = await _settingsStore.loadCommunityConfig();
    _proConfig = await _settingsStore.loadProConfig();
    _terracottaConfig = await _settingsStore.loadTerracottaConfig();
    _machineId = await _settingsStore.loadOrCreateMachineId();

    _proConsoleClient.onTokenRefreshed = (updatedToken) async {
      await _settingsStore.saveProTokenSet(updatedToken);
      if (_proSession != null) {
        _proSession = ProSession(
          user: _proSession!.user,
          tokenSet: updatedToken,
        );
        _notify();
      }
    };
    _proConsoleClient.onSessionExpired = () async {
      await _settingsStore.clearProTokenSet();
      _proSession = null;
      _proNetworks = const <ProNetwork>[];
      _proNoticeMessage = 'Pro 登录会话已过期，请重新登录';
      _addLog('pro', LogLevel.warn, 'Pro 登录会话已过期，已清除本地凭证');
      _notify();
    };

    _isElevated = await _binaryManager.checkIsElevated();
    await refreshBinaryStatus();

    _snapshot = ConnectionSnapshot.disconnected(
      _settings.activeEdition,
      coreVersion: _coreVersion,
    );

    final storedTokens = await _settingsStore.loadProTokenSet();
    if (storedTokens != null) {
      await _restoreProSession(storedTokens);
    }

    _initialized = true;
    _addLog(
      'app',
      LogLevel.info,
      '客户端初始化完成（当前模式：${_settings.activeEdition.label}）',
    );
    await _syncTray();
    _notify();
  }

  Future<void> _restoreProSession(ProTokenSet storedTokens) async {
    try {
      final fresh = await _proConsoleClient.ensureFreshToken(
        _proConfig.normalizedConsoleBaseUrl,
        storedTokens,
      );
      if (fresh.accessToken != storedTokens.accessToken) {
        await _settingsStore.saveProTokenSet(fresh);
      }
      final user = await _proConsoleClient.fetchCurrentUser(
        _proConfig.normalizedConsoleBaseUrl,
        fresh,
      );
      _proSession = ProSession(user: user, tokenSet: fresh);
      await _ensureWorkspaceSelection(user);
      await _loadProNetworksInternal();
    } on ProSessionExpiredException {
      await _settingsStore.clearProTokenSet();
      _proSession = null;
    } catch (error) {
      _addLog('pro', LogLevel.warn, '恢复 Pro 登录状态失败（可稍后重试）：$error');
    }
  }

  Future<void> refreshBinaryStatus() async {
    _binaries = await _binaryManager.resolveBinaries(_settings);
    if (_binaries?.coreExists == true) {
      _coreVersion = await _binaryManager.probeVersion(_binaries!.corePath);
      if (_coreVersion == null && _binaries?.cliExists == true) {
        _coreVersion = await _binaryManager.probeVersion(_binaries!.cliPath);
      }
    } else {
      _coreVersion = null;
    }
    _snapshot = _snapshot.copyWith(coreVersion: _coreVersion);
    _notify();
  }

  Future<void> updateSettings(AppSettings updated) async {
    final prevMinimize = _settings.minimizeToTrayOnClose;
    final prevSource = _settings.coreBinarySource;
    final prevCorePath = _settings.customCorePath;
    final prevCliPath = _settings.customCliPath;

    _settings = updated;
    await _settingsStore.saveSettings(updated);

    if (prevMinimize != updated.minimizeToTrayOnClose) {
      await _trayService.updateMinimizeToTray(updated.minimizeToTrayOnClose);
    }

    if (prevSource != updated.coreBinarySource ||
        prevCorePath != updated.customCorePath ||
        prevCliPath != updated.customCliPath) {
      await refreshBinaryStatus();
    }
    _notify();
  }

  Future<void> updateCommunityConfig(CommunityConfig updated) async {
    _communityConfig = updated;
    await _settingsStore.saveCommunityConfig(updated);
    _notify();
  }

  Future<void> resetCommunityAdvancedDefaults() async {
    final preserved = CommunityConfig(
      networkName: _communityConfig.networkName,
      networkSecret: _communityConfig.networkSecret,
      peerUris: _communityConfig.peerUris,
      dhcp: _communityConfig.dhcp,
      ipv4: _communityConfig.ipv4,
      hostname: _communityConfig.hostname,
    );
    await updateCommunityConfig(preserved);
    _addLog('community', LogLevel.info, '已重置社区版高级参数为默认值');
  }

  Future<void> updateProConfig(ProConfig updated) async {
    final workspaceChanged =
        updated.selectedWorkspaceId != _proConfig.selectedWorkspaceId;
    _proConfig = updated;
    await _settingsStore.saveProConfig(updated);
    _notify();
    if (workspaceChanged && _proSession != null) {
      await refreshProNetworks();
    }
  }

  Future<void> resetMachineId() async {
    _machineId = await _settingsStore.resetMachineId();
    _proConfig = _proConfig.copyWith(deviceId: '');
    await _settingsStore.saveProConfig(_proConfig);
    _addLog('pro', LogLevel.info, '已重新生成本机 Machine ID');
    _notify();
  }

  Future<void> updateTerracottaConfig(TerracottaConfig updated) async {
    _terracottaConfig = updated;
    await _settingsStore.saveTerracottaConfig(updated);
    _notify();
  }

  Future<TerracottaRoom> generateTerracottaRoomCode() async {
    final room = TerracottaRoom.create();
    _terracottaConfig = _terracottaConfig.copyWith(roomCode: room.code);
    await _settingsStore.saveTerracottaConfig(_terracottaConfig);
    _addLog('terracotta', LogLevel.info, '已生成陶瓦房间邀请码：${room.code}');
    _notify();
    return room;
  }

  Future<List<String>> refreshTerracottaPublicNodes({
    bool forceRefresh = true,
  }) async {
    if (_isRefreshingTerracottaNodes) {
      return terracottaPublicNodes;
    }
    _isRefreshingTerracottaNodes = true;
    _notify();
    try {
      final fetched = await _terracottaNodeListService.fetchHmclNodes(
        forceRefresh: forceRefresh,
      );
      _terracottaDynamicNodes = fetched;
      _addLog(
        'terracotta',
        LogLevel.info,
        '已同步 HMCL 公共节点（动态 ${fetched.length} 条，合并后共 ${terracottaPublicNodes.length} 条）',
      );
      return terracottaPublicNodes;
    } finally {
      _isRefreshingTerracottaNodes = false;
      _notify();
    }
  }

  Future<List<DiscoveredLanWorld>> scanMinecraftLanWorlds({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (_terracottaState.isScanningLan) {
      return _terracottaState.discoveredLanWorlds;
    }
    _terracottaState = _terracottaState.copyWith(isScanningLan: true);
    _notify();
    try {
      final worlds = await _lanService.scanLanWorlds(timeout: timeout);
      _terracottaState = _terracottaState.copyWith(
        isScanningLan: false,
        discoveredLanWorlds: worlds,
      );
      _addLog(
        'terracotta',
        LogLevel.info,
        worlds.isEmpty
            ? '局域网扫描完成，暂未发现 Minecraft 对局域网开放存档'
            : '发现 ${worlds.length} 个局域网存档：${worlds.map((w) => w.port).join(', ')}',
      );
      _notify();
      return worlds;
    } catch (error) {
      _terracottaState = _terracottaState.copyWith(isScanningLan: false);
      _addLog('terracotta', LogLevel.warn, '扫描局域网存档失败：$error');
      _notify();
      return const <DiscoveredLanWorld>[];
    }
  }

  Future<bool> relaunchAsAdmin() async {
    _addLog('system', LogLevel.info, '请求以管理员身份重新启动');
    return _binaryManager.relaunchAsAdministrator();
  }

  Future<void> downloadCore({String? versionOverride}) {
    return _enqueue(() async {
      final generation = _operationGeneration;
      await _downloadCoreInternal(
        generation,
        versionOverride: versionOverride,
        updateSnapshotPhase: true,
      );
    });
  }

  Future<ResolvedCoreBinaries> _downloadCoreInternal(
    int generation, {
    String? versionOverride,
    required bool updateSnapshotPhase,
  }) async {
    final prevSnapshot = _snapshot;
    if (updateSnapshotPhase) {
      _setSnapshot(
        _snapshot.copyWith(
          phase: ConnectionPhase.downloadingCore,
          statusMessage: '正在准备下载 ${platformTarget.displayLabel} 内核...',
          clearErrorDetail: true,
        ),
      );
    }

    try {
      var targetVersion =
          (versionOverride ?? _settings.preferredCoreVersion).trim();
      if (targetVersion.isEmpty) {
        _addLog('core', LogLevel.info, '正在查询最新稳定版 EasyTier 内核版本...');
        targetVersion = await _binaryManager.resolveLatestVersion(
          consoleBaseUrl: _proConfig.normalizedConsoleBaseUrl,
        );
      }

      if (generation != _operationGeneration) {
        throw StateError('操作已取消');
      }

      _addLog(
        'core',
        LogLevel.info,
        '开始下载 ${platformTarget.displayLabel} 内核 $targetVersion（通道：${_settings.downloadMirror.label}）',
      );

      final resolved = await _binaryManager.downloadAndInstallCore(
        version: targetVersion,
        mirror: _settings.downloadMirror,
        onProgress: (progress) {
          _downloadProgress = progress;
          if (updateSnapshotPhase) {
            _snapshot = _snapshot.copyWith(
              phase: ConnectionPhase.downloadingCore,
              statusMessage: progress.stageMessage,
            );
          }
          _notify();
        },
      );

      _downloadProgress = null;
      _binaries = resolved;
      _coreVersion =
          await _binaryManager.probeVersion(resolved.corePath) ??
          CoreBinaryManager.normalizeVersion(targetVersion);
      _addLog(
        'core',
        LogLevel.info,
        '${platformTarget.displayLabel} 内核安装完成：$_coreVersion',
      );

      if (updateSnapshotPhase) {
        _setSnapshot(
          ConnectionSnapshot.disconnected(
            _settings.activeEdition,
            statusMessage: '内核就绪 ($_coreVersion)',
            coreVersion: _coreVersion,
          ),
        );
      }
      return resolved;
    } catch (error) {
      _downloadProgress = null;
      _addLog('core', LogLevel.error, '内核下载失败：$error');
      if (updateSnapshotPhase) {
        _setSnapshot(
          prevSnapshot.copyWith(
            phase: ConnectionPhase.error,
            statusMessage: '内核下载失败',
            errorDetail: error.toString(),
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> switchEdition(ClientEdition target) {
    return _enqueue(() async {
      if (_settings.activeEdition == target) {
        return;
      }

      final wasActive =
          _snapshot.phase.isActive || _processRunner.isRunning;
      final generation = ++_operationGeneration;

      if (wasActive) {
        _setSnapshot(
          _snapshot.copyWith(
            phase: ConnectionPhase.switching,
            statusMessage: '正在切换至 ${target.label}...',
            clearErrorDetail: true,
          ),
        );
        await _stopActiveRuntime();
      }

      _settings = _settings.copyWith(activeEdition: target);
      _proNoticeMessage = null;
      _addLog('app', LogLevel.info, '已切换模式为：${target.label}');

      if (wasActive && _settings.autoReconnectOnSwitch) {
        await _settingsStore.saveSettings(_settings);
        if (_isEditionReadyForAutoConnect(target)) {
          await _connectInternal(generation);
          return;
        }
        _setSnapshot(
          ConnectionSnapshot.disconnected(
            target,
            statusMessage: '已切换至 ${target.label}（请完成配置后连接）',
            coreVersion: _coreVersion,
          ),
        );
        return;
      }

      _setSnapshot(
        ConnectionSnapshot.disconnected(
          target,
          coreVersion: _coreVersion,
        ),
      );
      await _settingsStore.saveSettings(_settings);
    });
  }

  bool _isEditionReadyForAutoConnect(ClientEdition edition) {
    if (_binaries?.isReady != true) return false;
    if (edition == ClientEdition.community) {
      return _communityConfig.validate() == null;
    }
    if (edition == ClientEdition.terracotta) {
      return _terracottaConfig.validate() == null;
    }
    if (_proConfig.authMethod == ProAuthMethod.deviceToken) {
      return _proConfig.manualBootstrapToken.trim().isNotEmpty;
    }
    return _proSession != null &&
        _proConfig.selectedWorkspaceId.trim().isNotEmpty &&
        _proConfig.selectedNetworkId.trim().isNotEmpty;
  }

  Future<void> toggleConnection() {
    if (_snapshot.phase.isActive || _processRunner.isRunning) {
      return disconnect();
    }
    return connect();
  }

  Future<void> connect() {
    return _enqueue(() async {
      final generation = ++_operationGeneration;
      await _connectInternal(generation);
    });
  }

  Future<void> disconnect() {
    return _enqueue(() async {
      _operationGeneration++;
      if (!_snapshot.phase.isActive && !_processRunner.isRunning) {
        _setSnapshot(
          ConnectionSnapshot.disconnected(
            _settings.activeEdition,
            coreVersion: _coreVersion,
          ),
        );
        return;
      }

      _setSnapshot(
        _snapshot.copyWith(
          phase: ConnectionPhase.disconnecting,
          statusMessage: '正在断开连接...',
          clearErrorDetail: true,
        ),
      );
      await _stopActiveRuntime();
      _proNoticeMessage = null;
      _addLog('app', LogLevel.info, '已断开网络连接');
      _setSnapshot(
        ConnectionSnapshot.disconnected(
          _settings.activeEdition,
          coreVersion: _coreVersion,
        ),
      );
    });
  }

  Future<void> shutdown() async {
    await _enqueue(() async {
      _operationGeneration++;
      cancelProDeviceAuth();
      await _stopActiveRuntime();
      await _trayService.dispose();
    });
  }

  Future<void> _connectInternal(int generation) async {
    final edition = _settings.activeEdition;
    _proNoticeMessage = null;

    try {
      // 1. Ensure binaries are ready (auto-download if managed and missing)
      var resolved = await _binaryManager.resolveBinaries(_settings);
      _binaries = resolved;
      if (!resolved.isReady) {
        if (_settings.coreBinarySource == CoreBinarySource.custom) {
          throw StateError(
            '未找到自定义 $coreExecutableName / $cliExecutableName，请在高级设置中检查路径',
          );
        }
        resolved = await _downloadCoreInternal(
          generation,
          updateSnapshotPhase: true,
        );
        _checkGeneration(generation);
      }

      switch (edition) {
        case ClientEdition.community:
          await _connectCommunity(generation, resolved);
        case ClientEdition.pro:
          await _connectPro(generation, resolved);
        case ClientEdition.terracotta:
          await _connectTerracotta(generation, resolved);
      }
    } catch (error) {
      if (generation != _operationGeneration) {
        return;
      }
      await _stopActiveRuntime();
      _addLog(
        edition.id,
        LogLevel.error,
        '连接失败：${redactSecretText(error.toString())}',
      );
      _setSnapshot(
        ConnectionSnapshot(
          activeEdition: edition,
          phase: ConnectionPhase.error,
          statusMessage: '连接失败',
          errorDetail: redactSecretText(error.toString()),
          coreVersion: _coreVersion,
        ),
      );
    }
  }

  Future<void> _connectCommunity(
    int generation,
    ResolvedCoreBinaries resolved,
  ) async {
    final validationError = _communityConfig.validate();
    if (validationError != null) {
      throw StateError(validationError);
    }
    if (!_communityConfig.noTun && !_isElevated) {
      if (platformTarget.isWindows) {
        throw StateError(
          '当前未以管理员权限运行，无法创建 ${platformTarget.tunDriverLabel} 虚拟网卡（请点击上方「提权重启」或开启无 TUN 模式）',
        );
      }
      _addLog(
        'community',
        LogLevel.warn,
        platformTarget.isLinux
            ? '当前非 root 权限运行；若未对 $coreExecutableName 执行 setcap cap_net_admin,cap_net_raw+ep，请提权重启或开启无 TUN 模式'
            : '当前非管理员权限运行；若 ${platformTarget.tunDriverLabel} 虚拟网卡创建失败，请提权重启或开启无 TUN 模式',
      );
    }

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.community,
        phase: ConnectionPhase.connecting,
        statusMessage: '正在启动社区版内核...',
        activeNetworkLabel: _communityConfig.networkName.trim(),
        coreVersion: _coreVersion,
      ),
    );

    final args = _communityConfig.toCliArguments();
    _addLog(
      'community',
      LogLevel.info,
      '启动参数：${_communityConfig.toRedactedCommandPreview(executable: resolved.corePath)}',
    );

    await _processRunner.start(
      executable: resolved.corePath,
      arguments: args,
      onLogLine: (line, {required isError}) {
        _addLog('core', isError ? LogLevel.warn : LogLevel.info, line);
      },
      onUnexpectedExit: (code) {
        _handleUnexpectedCoreExit(generation, ClientEdition.community, code);
      },
    );

    _checkGeneration(generation);

    final instanceName = _communityConfig.instanceName.trim().isEmpty
        ? CommunityConfig.defaultInstanceName
        : _communityConfig.instanceName.trim();

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.community,
        phase: ConnectionPhase.connected,
        statusMessage: '已连接',
        activeNetworkLabel: _communityConfig.networkName.trim(),
        connectedSince: DateTime.now(),
        coreVersion: _coreVersion,
      ),
    );

    _startStatusPolling(
      cliPath: resolved.cliPath,
      rpcPortalPort: _communityConfig.rpcPortalPort,
      instanceName: instanceName,
      generation: generation,
    );
  }

  Future<void> _connectPro(
    int generation,
    ResolvedCoreBinaries resolved,
  ) async {
    if (!_isElevated) {
      if (platformTarget.isWindows) {
        throw StateError(
          '当前未以管理员权限运行，无法创建 ${platformTarget.tunDriverLabel} 虚拟网卡（请点击上方「提权重启」）',
        );
      }
      _addLog(
        'pro',
        LogLevel.warn,
        platformTarget.isLinux
            ? '当前非 root 权限运行；若未对 $coreExecutableName 执行 setcap cap_net_admin,cap_net_raw+ep，${platformTarget.tunDriverLabel} 虚拟网卡创建可能失败'
            : '当前非管理员权限运行；若 ${platformTarget.tunDriverLabel} 虚拟网卡创建失败，请点击上方「提权重启」',
      );
    }

    if (_proConfig.authMethod == ProAuthMethod.deviceToken) {
      final token = _proConfig.manualBootstrapToken.trim();
      if (token.isEmpty) {
        throw StateError('请先填写 Pro 设备注册令牌（Bootstrap Token）');
      }

      _setSnapshot(
        ConnectionSnapshot(
          activeEdition: ClientEdition.pro,
          phase: ConnectionPhase.connecting,
          statusMessage: '正在通过设备令牌接入 Pro 网络...',
          activeNetworkLabel: '设备令牌模式',
          coreVersion: _coreVersion,
        ),
      );

      final args = _proConfig.buildProCoreArguments(
        configServer: _proConfig.normalizedManualConfigServer,
        bootstrapToken: token,
        machineId: _machineId,
      );
      _addLog(
        'pro',
        LogLevel.info,
        '启动参数：${redactSecretText('${resolved.corePath} ${args.join(' ')}')}',
      );

      await _processRunner.start(
        executable: resolved.corePath,
        arguments: args,
        onLogLine: (line, {required isError}) {
          _addLog('core', isError ? LogLevel.warn : LogLevel.info, line);
        },
        onUnexpectedExit: (code) {
          _handleUnexpectedCoreExit(generation, ClientEdition.pro, code);
        },
      );

      _checkGeneration(generation);

      _setSnapshot(
        ConnectionSnapshot(
          activeEdition: ClientEdition.pro,
          phase: ConnectionPhase.connected,
          statusMessage: '已连接',
          activeNetworkLabel: '设备令牌模式',
          connectedSince: DateTime.now(),
          coreVersion: _coreVersion,
        ),
      );

      _startStatusPolling(
        cliPath: resolved.cliPath,
        rpcPortalPort: _proConfig.rpcPortalPort,
        instanceName: null,
        generation: generation,
      );
      return;
    }

    // Console Account mode
    final session = _proSession;
    if (session == null) {
      throw StateError('请先登录 EasyTier Pro 控制台账号');
    }
    final workspaceId = _proConfig.selectedWorkspaceId.trim();
    if (workspaceId.isEmpty) {
      throw StateError('请选择 Pro 工作区');
    }
    final network = selectedProNetwork;
    final networkId = _proConfig.selectedNetworkId.trim();
    if (networkId.isEmpty) {
      throw StateError('请先选择要加入的 Pro 网络');
    }

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.pro,
        phase: ConnectionPhase.preparing,
        statusMessage: '正在向 Pro 控制台获取接入凭据...',
        activeNetworkLabel: network?.name ?? _proConfig.selectedNetworkName,
        coreVersion: _coreVersion,
      ),
    );

    final bootstrap = await _proConsoleClient.prepareCoreBootstrap(
      _proConfig.normalizedConsoleBaseUrl,
      session.tokenSet,
      workspaceId: workspaceId,
      enrollmentKeyId: _proConfig.enrollmentKeyId.trim().isEmpty
          ? null
          : _proConfig.enrollmentKeyId.trim(),
    );
    _checkGeneration(generation);

    if (bootstrap.enrollmentKeyId != null &&
        bootstrap.enrollmentKeyId != _proConfig.enrollmentKeyId) {
      _proConfig = _proConfig.copyWith(
        enrollmentKeyId: bootstrap.enrollmentKeyId,
      );
      await _settingsStore.saveProConfig(_proConfig);
    }

    _setSnapshot(
      _snapshot.copyWith(
        phase: ConnectionPhase.connecting,
        statusMessage: '正在启动 Pro 内核并注册本机设备...',
      ),
    );

    final args = _proConfig.buildProCoreArguments(
      configServer: bootstrap.configServer,
      bootstrapToken: bootstrap.bootstrapToken,
      machineId: _machineId,
    );
    _addLog(
      'pro',
      LogLevel.info,
      '启动参数：${redactSecretText('${resolved.corePath} ${args.join(' ')}')}',
    );

    await _processRunner.start(
      executable: resolved.corePath,
      arguments: args,
      onLogLine: (line, {required isError}) {
        _addLog('core', isError ? LogLevel.warn : LogLevel.info, line);
      },
      onUnexpectedExit: (code) {
        _handleUnexpectedCoreExit(generation, ClientEdition.pro, code);
      },
    );

    _checkGeneration(generation);

    final device = await _waitForLocalDeviceRegistration(
      generation: generation,
      workspaceId: workspaceId,
    );
    _checkGeneration(generation);

    if (device.id != _proConfig.deviceId) {
      _proConfig = _proConfig.copyWith(deviceId: device.id);
      await _settingsStore.saveProConfig(_proConfig);
    }

    if (!device.approved) {
      _proNoticeMessage = '设备已注册到控制台，正在等待管理员审批授权后方可加入网络';
      _addLog('pro', LogLevel.warn, _proNoticeMessage!);
    }

    final targetNetworkName =
        network?.name ?? _proConfig.selectedNetworkName;
    final targetRuntimeName =
        network?.effectiveInstanceName ??
        (_proConfig.selectedRuntimeNetworkName.isNotEmpty
            ? _proConfig.selectedRuntimeNetworkName
            : targetNetworkName);

    _setSnapshot(
      _snapshot.copyWith(
        statusMessage: '正在加入网络 $targetNetworkName...',
      ),
    );

    await _ensureSingleNetworkAttached(
      workspaceId: workspaceId,
      targetNetworkId: networkId,
      deviceId: device.id,
      generation: generation,
    );
    _checkGeneration(generation);

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.pro,
        phase: ConnectionPhase.connected,
        statusMessage: device.approved ? '已连接' : '已接入（等待设备审批）',
        activeNetworkLabel: targetNetworkName,
        connectedSince: DateTime.now(),
        coreVersion: _coreVersion,
      ),
    );

    _startStatusPolling(
      cliPath: resolved.cliPath,
      rpcPortalPort: _proConfig.rpcPortalPort,
      instanceName: targetRuntimeName,
      generation: generation,
    );
  }

  Future<void> _connectTerracotta(
    int generation,
    ResolvedCoreBinaries resolved,
  ) async {
    final validationError = _terracottaConfig.validate();
    if (validationError != null) {
      throw StateError(validationError);
    }
    if (_terracottaConfig.role == TerracottaRole.host) {
      await _connectTerracottaHost(generation, resolved);
    } else {
      await _connectTerracottaGuest(generation, resolved);
    }
  }

  Future<void> _connectTerracottaHost(
    int generation,
    ResolvedCoreBinaries resolved,
  ) async {
    final existingCode = _terracottaConfig.roomCode.trim();
    final room = existingCode.isEmpty
        ? TerracottaRoom.create()
        : TerracottaRoom.tryParse(existingCode);
    if (room == null) {
      throw StateError('无效的陶瓦房间邀请码');
    }
    if (existingCode != room.code) {
      _terracottaConfig = _terracottaConfig.copyWith(roomCode: room.code);
      await _settingsStore.saveTerracottaConfig(_terracottaConfig);
    }

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.terracotta,
        phase: ConnectionPhase.connecting,
        statusMessage: '正在创建陶瓦房间...',
        activeNetworkLabel: room.code,
        coreVersion: _coreVersion,
      ),
    );

    final playerName = _terracottaConfig.playerName.trim().isEmpty
        ? 'ET-ProComClient Host'
        : _terracottaConfig.playerName.trim();
    final hostProfile = TerracottaPlayerProfile(
      machineId: _machineId,
      name: playerName,
      vendor: _terracottaVendor,
      kind: 'HOST',
    );

    final server = TerracottaScaffoldingServer(
      mcPort: _terracottaConfig.hostPort,
      hostProfile: hostProfile,
      onProfilesChanged: (profiles) {
        if (generation != _operationGeneration || _disposed) return;
        _terracottaState = _terracottaState.copyWith(profiles: profiles);
        _notify();
      },
      onLog: (message) => _addLog('terracotta', LogLevel.info, message),
    );
    _scaffoldingServer = server;
    final scaffoldingPort = await server.start(bindPort: 0);
    _checkGeneration(generation);

    _terracottaDynamicNodes = await _terracottaNodeListService.fetchHmclNodes();
    _checkGeneration(generation);

    final args = _terracottaConfig.buildHostCoreArguments(
      room: room,
      scaffoldingPort: scaffoldingPort,
      extraPublicNodes: _terracottaDynamicNodes,
    );
    _addLog(
      'terracotta',
      LogLevel.info,
      '启动房主参数：${redactSecretText('${resolved.corePath} ${args.join(' ')}')}',
    );

    await _processRunner.start(
      executable: resolved.corePath,
      arguments: args,
      onLogLine: (line, {required isError}) {
        _addLog('core', isError ? LogLevel.warn : LogLevel.info, line);
      },
      onUnexpectedExit: (code) {
        _handleUnexpectedCoreExit(generation, ClientEdition.terracotta, code);
      },
    );
    _checkGeneration(generation);

    _terracottaState = _terracottaState.copyWith(
      activeRoomCode: room.code,
      activeRole: TerracottaRole.host,
      scaffoldingPort: scaffoldingPort,
      remoteMcPort: _terracottaConfig.hostPort,
      localJoinAddress: '',
      profiles: server.currentProfiles,
    );

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.terracotta,
        phase: ConnectionPhase.connected,
        statusMessage: '房间已就绪',
        virtualIpv4: TerracottaConfig.hostVirtualIpv4,
        activeNetworkLabel: room.code,
        connectedSince: DateTime.now(),
        coreVersion: _coreVersion,
      ),
    );

    _startStatusPolling(
      cliPath: resolved.cliPath,
      rpcPortalPort: _terracottaConfig.rpcPortalPort,
      instanceName: null,
      generation: generation,
    );
  }

  Future<void> _connectTerracottaGuest(
    int generation,
    ResolvedCoreBinaries resolved,
  ) async {
    final room = TerracottaRoom.tryParse(_terracottaConfig.roomCode);
    if (room == null) {
      throw StateError('请输入有效的陶瓦房间邀请码（格式：U/XXXX-XXXX-XXXX-XXXX）');
    }

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.terracotta,
        phase: ConnectionPhase.connecting,
        statusMessage: '正在加入陶瓦联机网络...',
        activeNetworkLabel: room.code,
        coreVersion: _coreVersion,
      ),
    );

    _terracottaDynamicNodes = await _terracottaNodeListService.fetchHmclNodes();
    _checkGeneration(generation);

    final args = _terracottaConfig.buildGuestCoreArguments(
      room: room,
      extraPublicNodes: _terracottaDynamicNodes,
    );
    _addLog(
      'terracotta',
      LogLevel.info,
      '启动房客参数：${redactSecretText('${resolved.corePath} ${args.join(' ')}')}',
    );

    await _processRunner.start(
      executable: resolved.corePath,
      arguments: args,
      onLogLine: (line, {required isError}) {
        _addLog('core', isError ? LogLevel.warn : LogLevel.info, line);
      },
      onUnexpectedExit: (code) {
        _handleUnexpectedCoreExit(generation, ClientEdition.terracotta, code);
      },
    );
    _checkGeneration(generation);

    // 1. Discover host peer advertising scaffolding-mc-server-<port>
    PeerInfo? hostPeer;
    int? hostScaffoldingPort;
    for (var attempt = 0; attempt < terracottaMaxDiscoveryAttempts; attempt++) {
      _checkGeneration(generation);
      try {
        final poll = await _statusPoller.poll(
          cliPath: resolved.cliPath,
          rpcPortalPort: _terracottaConfig.rpcPortalPort,
        );
        for (final peer in poll.peers) {
          if (peer.isLocal) continue;
          final parsedPort = TerracottaRoom.parseScaffoldingPortFromHostname(
            peer.hostname,
          );
          if (parsedPort != null && peer.ipv4.trim().isNotEmpty) {
            hostPeer = peer;
            hostScaffoldingPort = parsedPort;
            break;
          }
        }
        if (hostPeer != null && hostScaffoldingPort != null) {
          break;
        }
      } catch (_) {
        // Core RPC may still be warming up.
      }
      if (attempt + 1 < terracottaMaxDiscoveryAttempts) {
        await Future<void>.delayed(terracottaDiscoveryPollInterval);
      }
    }

    if (hostPeer == null || hostScaffoldingPort == null) {
      throw StateError('未在网络中发现陶瓦房主（请确认房主已开房且网络可访问陶瓦公共节点）');
    }
    _addLog(
      'terracotta',
      LogLevel.info,
      '发现房主节点 ${hostPeer.ipv4}:$hostScaffoldingPort',
    );

    _setSnapshot(
      _snapshot.copyWith(statusMessage: '正在建立 Scaffolding 通道...'),
    );

    // 2. Port-forward Scaffolding TCP port
    final localScaffoldingPort = await _portForwarder.allocateLocalPort();
    await _portForwarder.addForward(
      cliPath: resolved.cliPath,
      rpcPortalPort: _terracottaConfig.rpcPortalPort,
      protocol: 'tcp',
      localPort: localScaffoldingPort,
      remoteHost: hostPeer.ipv4,
      remotePort: hostScaffoldingPort,
    );
    _checkGeneration(generation);

    // 3. Connect and verify c:ping fingerprint
    TerracottaScaffoldingClient? client;
    for (var attempt = 0; attempt < terracottaMaxPingAttempts; attempt++) {
      _checkGeneration(generation);
      try {
        final candidate = await _terracottaClientConnector(
          '127.0.0.1',
          localScaffoldingPort,
        );
        final ok = await candidate.ping();
        if (ok) {
          client = candidate;
          break;
        }
        await candidate.close();
      } catch (_) {
        // Wait for forwarded tunnel readiness.
      }
      if (attempt + 1 < terracottaMaxPingAttempts) {
        await Future<void>.delayed(terracottaPingRetryInterval);
      }
    }
    if (client == null) {
      throw StateError('无法连接到房主 Scaffolding 服务，请检查网络连通性');
    }
    _scaffoldingClient = client;

    // 4. Negotiate optional protocols & query remote Minecraft port
    try {
      await client.fetchProtocols();
    } catch (_) {
      // Basic protocol fallback is allowed by Terracotta spec.
    }
    final remoteMcPort = await client.fetchServerPort();
    _checkGeneration(generation);

    // 5. Forward Minecraft TCP + UDP ports
    final localMcPort = await _portForwarder.allocateLocalPort(
      preferredPort: remoteMcPort,
    );
    await _portForwarder.addForward(
      cliPath: resolved.cliPath,
      rpcPortalPort: _terracottaConfig.rpcPortalPort,
      protocol: 'tcp',
      localPort: localMcPort,
      remoteHost: hostPeer.ipv4,
      remotePort: remoteMcPort,
    );
    await _portForwarder.addForward(
      cliPath: resolved.cliPath,
      rpcPortalPort: _terracottaConfig.rpcPortalPort,
      protocol: 'udp',
      localPort: localMcPort,
      remoteHost: hostPeer.ipv4,
      remotePort: remoteMcPort,
    );
    _checkGeneration(generation);

    // 6. Send initial player_ping & fetch profiles list
    final playerName = _terracottaConfig.playerName.trim().isEmpty
        ? 'ET-ProComClient Guest'
        : _terracottaConfig.playerName.trim();
    final localProfile = TerracottaPlayerProfile(
      machineId: _machineId,
      name: playerName,
      vendor: _terracottaVendor,
      kind: 'LOCAL',
    );
    await client.sendPlayerPing(localProfile);
    List<TerracottaPlayerProfile> profiles = <TerracottaPlayerProfile>[
      localProfile,
    ];
    try {
      profiles = await client.fetchPlayerProfiles(localMachineId: _machineId);
    } catch (_) {}
    _checkGeneration(generation);

    // 7. Optional LAN broadcast so Minecraft multiplayer list auto-discovers it
    if (_terracottaConfig.enableLanBroadcast) {
      final broadcaster = TerracottaLanBroadcaster(
        localPort: localMcPort,
        roomCode: room.code,
      );
      _lanBroadcaster = broadcaster;
      await broadcaster.start();
    }

    final joinAddress = localMcPort == TerracottaConfig.defaultMcPort
        ? '127.0.0.1'
        : '127.0.0.1:$localMcPort';

    _terracottaState = _terracottaState.copyWith(
      activeRoomCode: room.code,
      activeRole: TerracottaRole.guest,
      scaffoldingPort: hostScaffoldingPort,
      remoteMcPort: remoteMcPort,
      localJoinAddress: joinAddress,
      profiles: profiles,
    );

    _startTerracottaHeartbeat(
      generation: generation,
      client: client,
      localProfile: localProfile,
    );

    _addLog('terracotta', LogLevel.info, '已加入房间 ${room.code}，直连地址：$joinAddress');

    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: ClientEdition.terracotta,
        phase: ConnectionPhase.connected,
        statusMessage: '已加入房间',
        activeNetworkLabel: room.code,
        connectedSince: DateTime.now(),
        coreVersion: _coreVersion,
      ),
    );

    _startStatusPolling(
      cliPath: resolved.cliPath,
      rpcPortalPort: _terracottaConfig.rpcPortalPort,
      instanceName: null,
      generation: generation,
    );
  }

  void _startTerracottaHeartbeat({
    required int generation,
    required TerracottaScaffoldingClient client,
    required TerracottaPlayerProfile localProfile,
  }) {
    _terracottaHeartbeatTimer?.cancel();
    _terracottaHeartbeatTimer = Timer.periodic(
      terracottaHeartbeatInterval,
      (_) async {
        if (generation != _operationGeneration || _disposed || client.isClosed) {
          _terracottaHeartbeatTimer?.cancel();
          _terracottaHeartbeatTimer = null;
          return;
        }
        try {
          await client.sendPlayerPing(localProfile);
          final profiles = await client.fetchPlayerProfiles(
            localMachineId: localProfile.machineId,
          );
          if (generation != _operationGeneration || _disposed) return;
          _terracottaState = _terracottaState.copyWith(profiles: profiles);
          _notify();
        } catch (error) {
          if (generation == _operationGeneration && !_disposed) {
            _addLog('terracotta', LogLevel.warn, 'Scaffolding 心跳失败：$error');
          }
        }
      },
    );
  }

  Future<ProManagedDevice> _waitForLocalDeviceRegistration({
    required int generation,
    required String workspaceId,
  }) async {
    for (var attempt = 0; attempt < maxDeviceRegistrationAttempts; attempt++) {
      _checkGeneration(generation);
      final session = _proSession;
      if (session == null) {
        throw StateError('Pro 登录态已失效');
      }

      final devices = await _proConsoleClient.fetchDevices(
        _proConfig.normalizedConsoleBaseUrl,
        session.tokenSet,
        workspaceId,
      );
      for (final device in devices) {
        if (device.machineId == _machineId) {
          return device;
        }
      }

      if (attempt + 1 < maxDeviceRegistrationAttempts) {
        await Future<void>.delayed(deviceRegistrationPollInterval);
      }
    }
    throw StateError('本机设备在控制台注册超时，请检查与 Pro 控制台的网络连通性');
  }

  Future<void> _ensureSingleNetworkAttached({
    required String workspaceId,
    required String targetNetworkId,
    required String deviceId,
    required int generation,
  }) async {
    final session = _proSession;
    if (session == null) throw StateError('Pro 登录态已失效');
    final base = _proConfig.normalizedConsoleBaseUrl;

    // 1. Check and attach target network if not yet attached
    final targetNodes = await _proConsoleClient.fetchNetworkNodes(
      base,
      session.tokenSet,
      workspaceId,
      targetNetworkId,
    );
    _checkGeneration(generation);

    final alreadyAttached = targetNodes.any(
      (n) =>
          n.attached &&
          (n.deviceId == deviceId ||
              (n.machineId.isNotEmpty && n.machineId == _machineId)),
    );
    if (!alreadyAttached) {
      await _proConsoleClient.attachDeviceToNetwork(
        base,
        session.tokenSet,
        workspaceId: workspaceId,
        networkId: targetNetworkId,
        deviceId: deviceId,
      );
      _addLog('pro', LogLevel.info, '已将本机设备加入目标 Pro 网络');
    }

    // 2. Enforce single-network mode by detaching other attached networks if configured
    if (_proConfig.detachPreviousNetworkOnSwitch) {
      for (final network in _proNetworks) {
        if (network.id == targetNetworkId) continue;
        _checkGeneration(generation);
        try {
          final nodes = await _proConsoleClient.fetchNetworkNodes(
            base,
            session.tokenSet,
            workspaceId,
            network.id,
          );
          for (final node in nodes) {
            final matchesDevice =
                node.attached &&
                (node.deviceId == deviceId ||
                    (node.machineId.isNotEmpty && node.machineId == _machineId));
            if (matchesDevice) {
              await _proConsoleClient.removeNetworkNode(
                base,
                session.tokenSet,
                workspaceId: workspaceId,
                nodeId: node.id,
              );
              _addLog('pro', LogLevel.info, '已自动退出旧网络：${network.name}');
            }
          }
        } catch (error) {
          _addLog('pro', LogLevel.warn, '清理旧网络 ${network.name} 节点时出错：$error');
        }
      }
    }
  }

  Future<void> startProDeviceAuth() async {
    if (_isAuthenticatingPro) return;
    final authGen = ++_authGeneration;
    _isAuthenticatingPro = true;
    _pendingAuthPrompt = null;
    _proNoticeMessage = null;
    _notify();

    try {
      final base = _proConfig.normalizedConsoleBaseUrl;
      final prompt = await _proConsoleClient.startDeviceAuth(base);
      if (authGen != _authGeneration || _disposed) return;

      _pendingAuthPrompt = prompt;
      _addLog(
        'pro.auth',
        LogLevel.info,
        '已获取 Pro 设备授权码：${prompt.userCode}，请在浏览器中完成授权',
      );
      _notify();

      final targetUri = Uri.tryParse(prompt.verificationUriComplete);
      if (targetUri != null) {
        try {
          await _urlLauncher(targetUri);
        } catch (_) {}
      }

      final deadline = DateTime.now().toUtc().add(
        Duration(seconds: prompt.expiresIn),
      );
      var intervalSeconds = prompt.interval;

      while (DateTime.now().toUtc().isBefore(deadline)) {
        if (authGen != _authGeneration || _disposed) {
          return;
        }
        final result = await _proConsoleClient.pollDeviceAuthToken(
          base,
          prompt.deviceCode,
        );
        if (authGen != _authGeneration || _disposed) {
          return;
        }

        if (result.status == DeviceAuthPollStatus.completed &&
            result.tokenSet != null) {
          final tokenSet = result.tokenSet!;
          await _settingsStore.saveProTokenSet(tokenSet);
          final user = await _proConsoleClient.fetchCurrentUser(base, tokenSet);
          if (authGen != _authGeneration || _disposed) return;

          _proSession = ProSession(user: user, tokenSet: tokenSet);
          _pendingAuthPrompt = null;
          _isAuthenticatingPro = false;
          await _ensureWorkspaceSelection(user);
          await _loadProNetworksInternal();
          _addLog('pro.auth', LogLevel.info, 'EasyTier Pro 登录成功：${user.displayLabel}');
          _notify();
          return;
        }

        if (result.status == DeviceAuthPollStatus.slowDown) {
          intervalSeconds += result.intervalDelta;
        }

        await _waitForAuthPollInterval(Duration(seconds: intervalSeconds));
      }

      throw const ProAuthException('设备码登录超时，请重新发起登录');
    } catch (error) {
      if (authGen == _authGeneration && !_disposed) {
        _pendingAuthPrompt = null;
        _isAuthenticatingPro = false;
        _proNoticeMessage = error.toString();
        _addLog('pro.auth', LogLevel.error, 'Pro 登录失败：$error');
        _notify();
      }
    } finally {
      if (authGen == _authGeneration) {
        _cancelAuthPollTimer();
      }
    }
  }

  Future<void> _waitForAuthPollInterval(Duration delay) {
    _cancelAuthPollTimer();
    final completer = Completer<void>();
    _authPollCompleter = completer;
    _authPollTimer = Timer(delay, () {
      _authPollTimer = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
      if (identical(_authPollCompleter, completer)) {
        _authPollCompleter = null;
      }
    });
    return completer.future;
  }

  void _cancelAuthPollTimer() {
    _authPollTimer?.cancel();
    _authPollTimer = null;
    final completer = _authPollCompleter;
    _authPollCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void cancelProDeviceAuth() {
    if (!_isAuthenticatingPro && _pendingAuthPrompt == null) return;
    _authGeneration++;
    _cancelAuthPollTimer();
    _isAuthenticatingPro = false;
    _pendingAuthPrompt = null;
    _addLog('pro.auth', LogLevel.info, '已取消 Pro 设备码登录');
    _notify();
  }

  Future<void> logoutPro() async {
    await _enqueue(() async {
      cancelProDeviceAuth();
      if (_settings.activeEdition == ClientEdition.pro &&
          (_snapshot.phase.isActive || _processRunner.isRunning)) {
        _operationGeneration++;
        await _stopActiveRuntime();
        _setSnapshot(
          ConnectionSnapshot.disconnected(
            ClientEdition.pro,
            coreVersion: _coreVersion,
          ),
        );
      }
      await _settingsStore.clearProTokenSet();
      _proSession = null;
      _proNetworks = const <ProNetwork>[];
      _proNoticeMessage = null;
      _proConfig = _proConfig.copyWith(
        selectedWorkspaceId: '',
        selectedNetworkId: '',
        selectedNetworkName: '',
        selectedRuntimeNetworkName: '',
        deviceId: '',
      );
      await _settingsStore.saveProConfig(_proConfig);
      _addLog('pro.auth', LogLevel.info, '已退出 Pro 控制台账号');
      _notify();
    });
  }

  Future<void> refreshProNetworks() async {
    await _loadProNetworksInternal();
  }

  Future<void> selectProWorkspace(String workspaceId) async {
    if (workspaceId == _proConfig.selectedWorkspaceId) return;
    _proConfig = _proConfig.copyWith(
      selectedWorkspaceId: workspaceId,
      selectedNetworkId: '',
      selectedNetworkName: '',
      selectedRuntimeNetworkName: '',
    );
    await _settingsStore.saveProConfig(_proConfig);
    await _loadProNetworksInternal();
  }

  Future<void> selectProNetwork(ProNetwork network) async {
    _proConfig = _proConfig.copyWith(
      selectedNetworkId: network.id,
      selectedNetworkName: network.name,
      selectedRuntimeNetworkName: network.effectiveInstanceName,
    );
    await _settingsStore.saveProConfig(_proConfig);
    _notify();

    // If currently connected in Pro Console mode, switch network immediately
    if (_settings.activeEdition == ClientEdition.pro &&
        _proConfig.authMethod == ProAuthMethod.consoleAccount &&
        _snapshot.phase == ConnectionPhase.connected &&
        _proSession != null &&
        _proConfig.deviceId.isNotEmpty) {
      await _enqueue(() async {
        final generation = _operationGeneration;
        try {
          _setSnapshot(
            _snapshot.copyWith(
              statusMessage: '正在切换至网络 ${network.name}...',
            ),
          );
          await _ensureSingleNetworkAttached(
            workspaceId: _proConfig.selectedWorkspaceId,
            targetNetworkId: network.id,
            deviceId: _proConfig.deviceId,
            generation: generation,
          );
          _checkGeneration(generation);
          _activeInstanceName = network.effectiveInstanceName;
          _statusPoller.resetSpeedTracking();
          _setSnapshot(
            _snapshot.copyWith(
              statusMessage: '已连接',
              activeNetworkLabel: network.name,
            ),
          );
          await pollOnceNow();
        } catch (error) {
          _addLog('pro', LogLevel.error, '切换 Pro 网络失败：$error');
          _setSnapshot(
            _snapshot.copyWith(
              statusMessage: '切换网络失败',
              errorDetail: error.toString(),
            ),
          );
        }
      });
    }
  }

  Future<bool> openProWebConsole() async {
    final uri = Uri.tryParse(_proConfig.webConsoleUrl);
    if (uri == null) return false;
    return _urlLauncher(uri);
  }

  Future<bool> openVerificationUrl() async {
    final raw =
        _pendingAuthPrompt?.verificationUriComplete ??
        _pendingAuthPrompt?.verificationUri ??
        '';
    final uri = Uri.tryParse(raw);
    if (uri == null) return false;
    return _urlLauncher(uri);
  }

  Future<void> pollOnceNow() async {
    final cliPath = _binaries?.cliPath;
    final port = _activeRpcPort;
    if (cliPath == null || port == null || _pollInFlight) return;
    await _runPollCycle(
      cliPath: cliPath,
      rpcPortalPort: port,
      instanceName: _activeInstanceName,
      generation: _operationGeneration,
    );
  }

  void clearLogs() {
    _logs.clear();
    _notify();
  }

  Future<void> _ensureWorkspaceSelection(ProUser user) async {
    final workspaces = user.workspaces;
    if (workspaces.isEmpty) return;
    final current = _proConfig.selectedWorkspaceId;
    final exists = workspaces.any((w) => w.id == current);
    if (!exists) {
      _proConfig = _proConfig.copyWith(selectedWorkspaceId: workspaces.first.id);
      await _settingsStore.saveProConfig(_proConfig);
    }
  }

  Future<void> _loadProNetworksInternal() async {
    final session = _proSession;
    final workspaceId = _proConfig.selectedWorkspaceId.trim();
    if (session == null || workspaceId.isEmpty) {
      _proNetworks = const <ProNetwork>[];
      _notify();
      return;
    }

    _isLoadingProNetworks = true;
    _notify();

    try {
      final networks = await _proConsoleClient.fetchNetworks(
        _proConfig.normalizedConsoleBaseUrl,
        session.tokenSet,
        workspaceId,
      );
      _proNetworks = networks;
      final selectedExists = networks.any(
        (n) => n.id == _proConfig.selectedNetworkId,
      );
      if (!selectedExists && networks.isNotEmpty) {
        final first = networks.first;
        _proConfig = _proConfig.copyWith(
          selectedNetworkId: first.id,
          selectedNetworkName: first.name,
          selectedRuntimeNetworkName: first.effectiveInstanceName,
        );
        await _settingsStore.saveProConfig(_proConfig);
      } else if (selectedExists) {
        final matched = networks.firstWhere(
          (n) => n.id == _proConfig.selectedNetworkId,
        );
        if (matched.name != _proConfig.selectedNetworkName ||
            matched.effectiveInstanceName !=
                _proConfig.selectedRuntimeNetworkName) {
          _proConfig = _proConfig.copyWith(
            selectedNetworkName: matched.name,
            selectedRuntimeNetworkName: matched.effectiveInstanceName,
          );
          await _settingsStore.saveProConfig(_proConfig);
        }
      }
    } catch (error) {
      _addLog('pro', LogLevel.warn, '读取 Pro 网络列表失败：$error');
    } finally {
      _isLoadingProNetworks = false;
      _notify();
    }
  }

  void _startStatusPolling({
    required String cliPath,
    required int rpcPortalPort,
    required String? instanceName,
    required int generation,
  }) {
    _stopStatusPolling();
    _activeRpcPort = rpcPortalPort;
    _activeInstanceName = instanceName;
    _statusPoller.resetSpeedTracking();

    unawaited(
      _runPollCycle(
        cliPath: cliPath,
        rpcPortalPort: rpcPortalPort,
        instanceName: instanceName,
        generation: generation,
      ),
    );

    _pollTimer = Timer.periodic(statusPollInterval, (_) {
      if (generation != _operationGeneration || _disposed) {
        _stopStatusPolling();
        return;
      }
      if (_pollInFlight) return;
      unawaited(
        _runPollCycle(
          cliPath: cliPath,
          rpcPortalPort: rpcPortalPort,
          instanceName: instanceName,
          generation: generation,
        ),
      );
    });
  }

  Future<void> _runPollCycle({
    required String cliPath,
    required int rpcPortalPort,
    required String? instanceName,
    required int generation,
  }) async {
    _pollInFlight = true;
    try {
      final result = await _statusPoller.poll(
        cliPath: cliPath,
        rpcPortalPort: rpcPortalPort,
        instanceName: instanceName,
      );
      if (generation != _operationGeneration || _disposed) return;
      if (_snapshot.phase != ConnectionPhase.connected) return;

      _setSnapshot(
        _snapshot.copyWith(
          peers: result.peers,
          virtualIpv4: result.virtualIpv4.isNotEmpty
              ? result.virtualIpv4
              : _snapshot.virtualIpv4,
          hostname: result.hostname.isNotEmpty
              ? result.hostname
              : _snapshot.hostname,
          rxBytes: result.rxBytes,
          txBytes: result.txBytes,
          rxRateBps: result.rxRateBps,
          txRateBps: result.txRateBps,
        ),
      );
    } catch (_) {
      // Transient RPC readiness errors during startup are expected; keep polling.
    } finally {
      _pollInFlight = false;
    }
  }

  void _stopStatusPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _activeRpcPort = null;
    _activeInstanceName = null;
    _pollInFlight = false;
    _statusPoller.resetSpeedTracking();
  }

  Future<void> _stopTerracottaRuntime() async {
    _terracottaHeartbeatTimer?.cancel();
    _terracottaHeartbeatTimer = null;

    _lanBroadcaster?.stop();
    _lanBroadcaster = null;

    final client = _scaffoldingClient;
    _scaffoldingClient = null;
    if (client != null) {
      await client.close();
    }

    final server = _scaffoldingServer;
    _scaffoldingServer = null;
    if (server != null) {
      await server.stop();
    }

    _terracottaState = _terracottaState.copyWith(
      activeRoomCode: '',
      clearActiveRole: true,
      clearScaffoldingPort: true,
      clearRemoteMcPort: true,
      localJoinAddress: '',
      profiles: const <TerracottaPlayerProfile>[],
    );
  }

  Future<void> _stopActiveRuntime() async {
    _stopStatusPolling();
    await _stopTerracottaRuntime();
    await _processRunner.stop();
  }

  void _handleUnexpectedCoreExit(
    int generation,
    ClientEdition edition,
    int exitCode,
  ) {
    if (generation != _operationGeneration || _disposed) {
      return;
    }
    _stopStatusPolling();
    unawaited(_stopTerracottaRuntime());
    _addLog(
      edition.id,
      LogLevel.error,
      'EasyTier 核心进程意外退出（退出码：$exitCode）',
    );
    _setSnapshot(
      ConnectionSnapshot(
        activeEdition: edition,
        phase: ConnectionPhase.error,
        statusMessage: '核心进程意外退出',
        errorDetail: 'easytier-core 退出码：$exitCode，请检查日志排查配置或权限问题',
        coreVersion: _coreVersion,
      ),
    );
  }

  void _checkGeneration(int generation) {
    if (generation != _operationGeneration || _disposed) {
      throw StateError('操作已被新请求取代');
    }
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final completer = Completer<void>();
    final previous = _actionQueue;

    Future<void> runAction() async {
      try {
        await action();
        if (!completer.isCompleted) completer.complete();
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    }

    late final Future<void> next;
    if (previous == null) {
      next = runAction();
    } else {
      next = previous.catchError((_) {}).then((_) => runAction());
    }

    _actionQueue = next;
    next.whenComplete(() {
      if (identical(_actionQueue, next)) {
        _actionQueue = null;
      }
    });
    return completer.future;
  }

  void _setSnapshot(ConnectionSnapshot next) {
    _snapshot = next;
    unawaited(_syncTray());
    _notify();
  }

  Future<void> _syncTray() async {
    try {
      await _trayService.updateSnapshot(_snapshot);
    } catch (_) {}
  }

  void _addLog(String source, LogLevel level, String message) {
    final sanitized = redactSecretText(message);
    _logs.addLast(
      LogEntry(
        timestamp: DateTime.now(),
        source: source,
        level: level,
        message: sanitized,
      ),
    );
    while (_logs.length > maxLogEntries) {
      _logs.removeFirst();
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authGeneration++;
    _operationGeneration++;
    _cancelAuthPollTimer();
    _stopStatusPolling();
    unawaited(_stopTerracottaRuntime());
    unawaited(_processRunner.stop());
    _binaryManager.dispose();
    _proConsoleClient.dispose();
    _terracottaNodeListService.dispose();
    super.dispose();
  }
}
